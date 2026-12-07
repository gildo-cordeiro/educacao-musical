-- Lessons of a day, created from the weekly slots when the day is opened (issue #13, ADR 0018).

-- Server time is UTC; after 21:00 in Brazil current_date is already tomorrow.
create or replace function school_today() returns date
language sql stable as $$
  select (now() at time zone 'America/Sao_Paulo')::date;
$$;

create table holidays (
  date date primary key,
  name text
);

alter table holidays enable row level security;
create policy owner_all on holidays for all to authenticated using (is_owner()) with check (is_owner());
create policy read_holidays on holidays for select to authenticated using (true);

-- A lesson keeps its own teacher, room and time: a make-up lesson (#15) has no slot,
-- and editing a slot must not rewrite the lessons already given.
alter table lessons
  add column teacher_id   bigint references teachers(id),
  add column room_id      bigint references rooms(id),
  add column start_time   time,
  add column duration_min smallint not null default 60;

update lessons l
   set teacher_id = s.teacher_id, room_id = s.room_id, start_time = s.start_time, duration_min = s.duration_min
  from slots s
 where s.id = l.slot_id;

alter table lessons
  alter column teacher_id set not null,
  alter column room_id set not null,
  alter column start_time set not null,
  alter column slot_id drop not null;

create index lessons_date on lessons (date);

-- The attendance rows of a lesson are its students; status stays null until the teacher marks it (#14).
alter table attendance
  alter column status drop default,
  alter column status drop not null;

-- Students of a slot on a date: billing's rule, so no lessons appear before an enrollment was registered.
create or replace function slot_students_on(p_slot bigint, p_date date) returns table (student_id bigint)
language sql stable security definer set search_path = public as $$
  select distinct e.student_id
    from enrollment_slots es join enrollments e on e.id = es.enrollment_id
   where es.slot_id = p_slot and e.status = 'active'
     and p_date >= greatest(e.start_date, e.created_at::date);
$$;

-- A lesson nobody has touched yet: no attendance marked, no report, not a make-up's original.
create or replace function lesson_untouched(l lessons) returns boolean
language sql stable security definer set search_path = public as $$
  select l.status = 'scheduled' and l.report is null
     and not exists (select 1 from attendance a where a.lesson_id = l.id and a.status is not null)
     and not exists (select 1 from lessons m where m.makeup_for_id = l.id);
$$;

-- Idempotent: opening a day again only brings its lessons up to date with the slots and enrollments.
-- Past days keep the students they had; from today on, students who left are taken out.
create or replace function generate_lessons(p_date date) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_count int;
begin
  insert into lessons (slot_id, date, teacher_id, room_id, start_time, duration_min)
  select s.id, p_date, s.teacher_id, s.room_id, s.start_time, s.duration_min
    from slots s
   where s.active and s.weekday = extract(dow from p_date)
     and exists (select 1 from slot_students_on(s.id, p_date))
  on conflict (slot_id, date) do nothing;
  get diagnostics v_count = row_count;

  if p_date >= school_today() then
    delete from attendance a
     using lessons l
     where a.lesson_id = l.id and l.date = p_date and l.slot_id is not null and l.status = 'scheduled'
       and a.status is null
       and a.student_id not in (select student_id from slot_students_on(l.slot_id, p_date));
    delete from lessons l
     where l.date = p_date and l.slot_id is not null and lesson_untouched(l)
       and not exists (select 1 from slot_students_on(l.slot_id, p_date));
  end if;

  insert into attendance (lesson_id, student_id)
  select l.id, st.student_id
    from lessons l join slots s on s.id = l.slot_id
         cross join lateral slot_students_on(l.slot_id, p_date) st
   where l.date = p_date and s.active and l.status = 'scheduled'
  on conflict (lesson_id, student_id) do nothing;

  return v_count;
end $$;

revoke execute on function slot_students_on(bigint, date) from public, anon, authenticated;
revoke execute on function lesson_untouched(lessons) from public, anon, authenticated;
revoke execute on function generate_lessons(date) from public, anon;
grant execute on function generate_lessons(date) to authenticated;

-- Moving a slot drops its upcoming untouched lessons; the next opening of each day recreates them.
create or replace function reset_upcoming_lessons() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from lessons l where l.slot_id = new.id and l.date >= school_today() and lesson_untouched(l);
  return new;
end $$;

create trigger trg_reset_upcoming_lessons
after update of weekday, start_time, duration_min, room_id, teacher_id, active on slots
for each row
when ((old.weekday, old.start_time, old.duration_min, old.room_id, old.teacher_id, old.active)
      is distinct from (new.weekday, new.start_time, new.duration_min, new.room_id, new.teacher_id, new.active))
execute function reset_upcoming_lessons();

-- Teachers read and update their own lessons (report and attendance come in #14); only the owner
-- creates, moves or cancels them.
drop policy teacher_lessons on lessons;
create policy teacher_read_lessons on lessons for select to authenticated using (teacher_id = my_teacher_id());
create policy teacher_update_lessons on lessons for update to authenticated
  using (teacher_id = my_teacher_id()) with check (teacher_id = my_teacher_id());

drop policy teacher_attendance on attendance;
create policy teacher_read_attendance on attendance for select to authenticated
  using (exists (select 1 from lessons l where l.id = lesson_id and l.teacher_id = my_teacher_id()));
create policy teacher_update_attendance on attendance for update to authenticated
  using (exists (select 1 from lessons l where l.id = lesson_id and l.teacher_id = my_teacher_id()))
  with check (exists (select 1 from lessons l where l.id = lesson_id and l.teacher_id = my_teacher_id()));

create or replace function check_lesson_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if is_owner() or auth.uid() is null then
    return new;
  end if;
  if (new.slot_id, new.date, new.teacher_id, new.room_id, new.start_time, new.duration_min, new.makeup_for_id)
     is distinct from
     (old.slot_id, old.date, old.teacher_id, old.room_id, old.start_time, old.duration_min, old.makeup_for_id) then
    raise exception 'Só o dono pode mudar o dia, o horário ou a sala de uma aula.';
  end if;
  if (new.status = 'cancelled') <> (old.status = 'cancelled') then
    raise exception 'Só o dono pode cancelar uma aula.';
  end if;
  return new;
end $$;

create trigger trg_check_lesson_change
before update on lessons
for each row execute function check_lesson_change();
