-- Make-up lessons for absences marked "Falta com reposição" (issue #15, ADR 0023).

-- A make-up is an ordinary lesson with no slot: makeup_for_id points to the lesson that was missed and its
-- only attendance row is the student who missed it. It is 'scheduled' and then 'held' like any other lesson.

create index lessons_makeup_for on lessons (makeup_for_id) where makeup_for_id is not null;

-- The live make-up of one absence. A cancelled one doesn't count, so the owner cancelling it frees the absence.
create or replace function makeup_of(p_lesson bigint, p_student bigint) returns lessons
language sql stable security definer set search_path = public as $$
  select m.*
    from lessons m join attendance a on a.lesson_id = m.id
   where m.makeup_for_id = p_lesson and a.student_id = p_student and m.status <> 'cancelled'
   limit 1;
$$;

-- Teacher, student or room already taken at that time: another lesson of the day, or a weekly slot whose lesson
-- hasn't been created yet (lessons only exist once their day is opened, ADR 0021).
create or replace function lesson_time_taken(p_date date, p_start time, p_duration int,
                                             p_teacher bigint, p_student bigint, p_room bigint) returns text
language sql stable security definer set search_path = public as $$
  select case
    when bool_or(teacher_id = p_teacher) then 'O professor já tem aula nesse horário.'
    when bool_or(has_student) then 'O aluno já tem aula nesse horário.'
    when bool_or(room_id = p_room) then 'A sala já está ocupada nesse horário.'
  end
  from (
    select l.teacher_id, l.room_id,
           exists (select 1 from attendance a where a.lesson_id = l.id and a.student_id = p_student) as has_student
      from lessons l
     where l.date = p_date and l.status <> 'cancelled'
       and minute_range(l.start_time, l.duration_min) && minute_range(p_start, p_duration)
    union all
    select s.teacher_id, s.room_id,
           exists (select 1 from slot_students_on(s.id, p_date) st where st.student_id = p_student)
      from slots s
     where s.active and s.weekday = extract(dow from p_date)
       and minute_range(s.start_time, s.duration_min) && minute_range(p_start, p_duration)
       and exists (select 1 from slot_students_on(s.id, p_date))
       and not exists (select 1 from lessons l where l.slot_id = s.id and l.date = p_date and l.status = 'cancelled')
  ) busy;
$$;

-- The teacher of the missed lesson (or the owner) schedules the make-up, with the same teacher and length.
-- Calling it again for the same absence moves the make-up, as long as nothing was recorded on it yet.
-- Security definer because teachers can't insert lessons or attendance; the checks below stand in for RLS.
create or replace function schedule_makeup(p_lesson bigint, p_student bigint, p_date date, p_start time, p_room bigint)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_original lessons;
  v_current lessons;
  v_taken text;
  v_id bigint;
begin
  select * into v_original from lessons where id = p_lesson;
  if not found or not (is_owner() or v_original.teacher_id = my_teacher_id()) then
    raise exception 'Aula não encontrada.';
  end if;
  -- The lock keeps two calls at once from giving one absence two make-ups.
  perform 1 from attendance
   where lesson_id = p_lesson and student_id = p_student and status = 'absent_makeup'
     for update;
  if not found then
    raise exception 'Só uma falta com reposição pode ter reposição agendada.';
  end if;
  if p_date is null or p_start is null or p_room is null then
    raise exception 'Informe a data, a hora e a sala da reposição.';
  end if;
  if not exists (select 1 from rooms where id = p_room) then
    raise exception 'Sala não encontrada.';
  end if;
  if p_date < school_today() then
    raise exception 'A reposição não pode ser numa data passada.';
  end if;
  if p_date + p_start < v_original.date + v_original.start_time + make_interval(mins => v_original.duration_min) then
    raise exception 'A reposição tem que ser depois da aula perdida.';
  end if;
  if exists (select 1 from holidays where date = p_date) then
    raise exception 'Este dia é feriado: escolha outra data para a reposição.';
  end if;

  v_current := makeup_of(p_lesson, p_student);
  if v_current.id is not null then
    if not lesson_untouched(v_current) then
      raise exception 'Esta reposição já foi registrada: não dá para remarcar.';
    end if;
    delete from lessons where id = v_current.id;
  end if;

  v_taken := lesson_time_taken(p_date, p_start, v_original.duration_min, v_original.teacher_id, p_student, p_room);
  if v_taken is not null then
    raise exception '%', v_taken;
  end if;

  insert into lessons (date, teacher_id, room_id, start_time, duration_min, makeup_for_id)
  values (p_date, v_original.teacher_id, p_room, p_start, v_original.duration_min, p_lesson)
  returning id into v_id;
  insert into attendance (lesson_id, student_id) values (v_id, p_student);
  return v_id;
end $$;

-- Undo a make-up scheduled by mistake, before anything is recorded on it.
create or replace function unschedule_makeup(p_lesson bigint, p_student bigint) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_original lessons;
  v_current lessons;
begin
  select * into v_original from lessons where id = p_lesson;
  if not found or not (is_owner() or v_original.teacher_id = my_teacher_id()) then
    raise exception 'Aula não encontrada.';
  end if;
  v_current := makeup_of(p_lesson, p_student);
  if v_current.id is null then
    raise exception 'Esta falta não tem reposição agendada.';
  end if;
  if not lesson_untouched(v_current) then
    raise exception 'Esta reposição já foi registrada: não dá para desmarcar.';
  end if;
  delete from lessons where id = v_current.id;
end $$;

revoke execute on function makeup_of(bigint, bigint) from public, anon, authenticated;
revoke execute on function lesson_time_taken(date, time, int, bigint, bigint, bigint) from public, anon, authenticated;
revoke execute on function schedule_makeup(bigint, bigint, date, time, bigint) from public, anon;
revoke execute on function unschedule_makeup(bigint, bigint) from public, anon;
grant execute on function schedule_makeup(bigint, bigint, date, time, bigint) to authenticated;
grant execute on function unschedule_makeup(bigint, bigint) to authenticated;

-- An absence with a make-up keeps its mark and its row, so the make-up never loses the lesson it replaces.
create or replace function check_makeup_absence() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.status = 'absent_makeup'
     and (new.status, new.lesson_id, new.student_id) is distinct from (old.status, old.lesson_id, old.student_id)
     and (makeup_of(old.lesson_id, old.student_id)).id is not null then
    raise exception 'Esta falta já tem reposição agendada: desmarque a reposição antes de mudar a presença.';
  end if;
  return new;
end $$;

create trigger trg_check_makeup_absence
before update of status, lesson_id, student_id on attendance
for each row execute function check_makeup_absence();
