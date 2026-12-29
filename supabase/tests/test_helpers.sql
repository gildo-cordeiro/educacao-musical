-- Fixtures only: the real save_enrollment and generate_lessons moved to the API (ADR 0050). These keep the old behaviour
-- so SQL tests of the rules still in the database (attendance, make-ups, school isolation) can build their data.

create or replace function test_save_enrollment(
  p_id bigint, p_student_id bigint, p_instrument_id bigint, p_teacher_id bigint, p_plan_id bigint,
  p_monthly_fee numeric, p_start_date date, p_due_day int, p_status enrollment_status,
  p_slot_ids bigint[]
) returns bigint
language plpgsql set search_path = public as $$
declare
  v_id bigint := p_id;
  v_slots bigint[] := array(select distinct unnest(coalesce(p_slot_ids, '{}')) order by 1);
  v_needed int := (select classes_per_week from plans where id = p_plan_id);
begin
  if not is_owner() then
    raise exception 'Só o dono pode salvar matrículas.';
  end if;
  if p_status = 'active' and cardinality(v_slots) <> v_needed then
    raise exception 'O plano tem % aula(s) por semana: escolha % horário(s).', v_needed, v_needed;
  end if;

  if v_id is null then
    insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, status)
    values (p_student_id, p_instrument_id, p_teacher_id, p_plan_id, p_monthly_fee, p_start_date, p_due_day, p_status)
    returning id into v_id;
  else
    delete from enrollment_slots where enrollment_id = v_id;
    update enrollments
       set student_id = p_student_id, instrument_id = p_instrument_id, teacher_id = p_teacher_id,
           plan_id = p_plan_id, monthly_fee = p_monthly_fee, start_date = p_start_date,
           due_day = p_due_day, status = p_status
     where id = v_id;
    if not found then
      raise exception 'Matrícula não encontrada.';
    end if;
  end if;

  insert into enrollment_slots (enrollment_id, slot_id) select v_id, unnest(v_slots);
  return v_id;
end $$;

create or replace function test_generate_lessons(p_date date) returns integer
language plpgsql security definer set search_path = public as $$
declare
  v_count int;
  v_all boolean := auth.uid() is null;
  v_school bigint := current_school_id();
begin
  if not v_all and active_role() is null then
    raise exception 'Seu login não tem um perfil ativo nesta escola.';
  end if;
  insert into lessons (slot_id, date, teacher_id, room_id, start_time, duration_min)
  select s.id, p_date, s.teacher_id, s.room_id, s.start_time, s.duration_min
    from slots s
   where s.active and s.weekday = extract(dow from p_date)
     and (v_all or s.school_id = v_school)
     and exists (select 1 from slot_students_on(s.id, p_date))
  on conflict (slot_id, date) do nothing;
  get diagnostics v_count = row_count;

  if p_date >= school_today() then
    delete from attendance a
     using lessons l
     where a.lesson_id = l.id and l.date = p_date and l.slot_id is not null and l.status = 'scheduled'
       and (v_all or l.school_id = v_school)
       and a.status is null
       and a.student_id not in (select student_id from slot_students_on(l.slot_id, p_date));
    delete from lessons l
     where l.date = p_date and l.slot_id is not null and lesson_untouched(l)
       and (v_all or l.school_id = v_school)
       and not exists (select 1 from slot_students_on(l.slot_id, p_date));
  end if;

  insert into attendance (lesson_id, student_id)
  select l.id, st.student_id
    from lessons l join slots s on s.id = l.slot_id
         cross join lateral slot_students_on(l.slot_id, p_date) st
   where l.date = p_date and s.active and l.status = 'scheduled'
     and (v_all or l.school_id = v_school)
  on conflict (lesson_id, student_id) do nothing;

  return v_count;
end $$;

revoke execute on function test_save_enrollment(bigint, bigint, bigint, bigint, bigint, numeric, date, int, enrollment_status, bigint[]) from public, anon;
grant execute on function test_save_enrollment(bigint, bigint, bigint, bigint, bigint, numeric, date, int, enrollment_status, bigint[]) to authenticated;
revoke execute on function test_generate_lessons(date) from public, anon;
grant execute on function test_generate_lessons(date) to authenticated;
