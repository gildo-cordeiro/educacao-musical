-- Weekly slots and their link to enrollments (issue #6, ADR 0017).

-- Stable names, so the app can turn a double booking into a clear message.
alter table slots rename constraint slots_room_id_weekday_minute_range_excl to slots_room_conflict;
alter table slots rename constraint slots_teacher_id_weekday_minute_range_excl to slots_teacher_conflict;

alter table slots add constraint slots_capacity_matches_kind
  check ((kind = 'individual') = (capacity = 1));

create or replace function slot_label(s slots) returns text
language sql stable as $$
  select (array['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'])[s.weekday + 1]
         || ' às ' || to_char(s.start_time, 'HH24:MI');
$$;

create or replace function slot_taken(p_slot bigint, p_except_enrollment bigint default null) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from enrollment_slots es join enrollments e on e.id = es.enrollment_id
   where es.slot_id = p_slot and e.status = 'active'
     and e.id is distinct from p_except_enrollment;
$$;

-- Checks one slot of an enrollment; used when a link is added and when the enrollment changes.
create or replace function check_slot_for_enrollment(p_slot bigint, e enrollments) returns void
language plpgsql security definer set search_path = public as $$
declare
  s slots;
begin
  -- Locking the slot serializes concurrent enrollments competing for its last spot.
  select * into s from slots where id = p_slot for update;
  if s.teacher_id <> e.teacher_id then
    raise exception 'O horário de % é de outro professor.', slot_label(s);
  end if;
  if e.status <> 'active' then
    return;
  end if;
  if not s.active then
    raise exception 'O horário de % está desativado.', slot_label(s);
  end if;
  if slot_taken(s.id, e.id) >= s.capacity then
    raise exception 'O horário de % já está cheio.', slot_label(s);
  end if;
  if exists (
    select 1 from enrollment_slots es
      join enrollments o on o.id = es.enrollment_id
      join slots x on x.id = es.slot_id
     where o.student_id = e.student_id and o.status = 'active' and o.id <> e.id
       and x.weekday = s.weekday
       and minute_range(x.start_time, x.duration_min) && minute_range(s.start_time, s.duration_min)
  ) then
    raise exception 'O aluno já tem outra aula nesse horário (%).', slot_label(s);
  end if;
end $$;

create or replace function check_enrollment_slot() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform check_slot_for_enrollment(new.slot_id, (select e from enrollments e where e.id = new.enrollment_id));
  return new;
end $$;

create trigger trg_check_enrollment_slot
before insert or update on enrollment_slots
for each row execute function check_enrollment_slot();

-- A slot with students keeps its teacher and stays active; deleting it would silently drop them.
create or replace function check_slot_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_taken int := slot_taken(old.id);
begin
  if v_taken = 0 then
    return coalesce(new, old);
  end if;
  if tg_op = 'DELETE' then
    raise exception 'Este horário tem alunos matriculados: tire-os nas matrículas antes.';
  end if;
  if new.teacher_id <> old.teacher_id then
    raise exception 'Este horário tem alunos matriculados: não dá para trocar o professor.';
  end if;
  if not new.active then
    raise exception 'Este horário tem alunos matriculados: tire-os nas matrículas antes de desativar.';
  end if;
  if new.capacity < v_taken then
    raise exception 'Este horário já tem % alunos: as vagas não podem ser menos que isso.', v_taken;
  end if;
  return new;
end $$;

create trigger trg_check_slot_change
before update or delete on slots
for each row execute function check_slot_change();

-- Reactivating an ended enrollment, or moving it to another student or teacher, re-checks the slots it kept.
create or replace function check_enrollment_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_slot bigint;
begin
  for v_slot in select slot_id from enrollment_slots where enrollment_id = new.id order by slot_id loop
    perform check_slot_for_enrollment(v_slot, new);
  end loop;
  return new;
end $$;

create trigger trg_check_enrollment_change
before update of teacher_id, student_id, status on enrollments
for each row execute function check_enrollment_change();

-- Saves an enrollment and its slots in one transaction, so an enrollment never ends up half saved.
-- Runs with the caller's rights: RLS still decides who may write.
create or replace function save_enrollment(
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

revoke execute on function slot_taken(bigint, bigint) from public, anon, authenticated;
revoke execute on function check_slot_for_enrollment(bigint, enrollments) from public, anon, authenticated;

revoke execute on function save_enrollment(bigint, bigint, bigint, bigint, bigint, numeric, date, int, enrollment_status, bigint[])
  from public, anon;
grant execute on function save_enrollment(bigint, bigint, bigint, bigint, bigint, numeric, date, int, enrollment_status, bigint[])
  to authenticated;
