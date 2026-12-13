\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'gildo@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', '{"name": "Ana"}'),
  ('00000000-0000-0000-0000-000000000003', 'sem-professor@test', null);

insert into teachers (profile_id, name, pix_key) values ('00000000-0000-0000-0000-000000000002', 'Ana', 'pix-ana');
insert into teacher_instruments select id, 1 from teachers;
insert into guardians (name, cpf) values ('Mãe do Caio', '111');
insert into students (name, guardian_id) select 'Caio', id from guardians;
insert into leads (name, teacher_id, status, student_id)
select 'Caio', t.id, 'enrolled', s.id from teachers t, students s;
insert into slots (teacher_id, room_id, weekday, start_time) select id, 1, 1, '10:00' from teachers;
insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day)
select s.id, 1, t.id, 1, 60, 10 from students s, teachers t;
insert into enrollment_slots select e.id, s.id from enrollments e, slots s;
insert into lessons (slot_id, date, teacher_id, room_id, start_time)
select id, school_today() - 7, teacher_id, room_id, start_time from slots;
insert into attendance (lesson_id, student_id, status) select l.id, s.id, 'present' from lessons l, students s;
insert into holidays values ('2026-12-25', 'Natal');
update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix';

create temp table counts_before as
select t, (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from %I', t), false, true, '')))[1]::text::int as n
  from unnest(array['instruments', 'rooms', 'plans', 'teachers', 'teacher_instruments', 'guardians', 'students',
    'leads', 'enrollments', 'slots', 'enrollment_slots', 'lessons', 'attendance', 'invoices', 'payouts',
    'holidays']) t;

\ir ../../migrations/0022_schools.sql

do $$
declare
  v_school bigint;
  r record;
  n int;
begin
  assert (select count(*) from schools) = 1, 'the migration creates one school';
  select id into v_school from schools where name = 'Educação Musical';
  assert v_school is not null, 'the school is Educação Musical';

  for r in select * from counts_before loop
    assert r.n > 0, format('the test has data in %s', r.t);
    execute format('select count(*) from %I where school_id = $1', r.t) into n using v_school;
    assert n = r.n, format('every row of %s moves to the school (%s of %s)', r.t, n, r.n);
    assert exists (select 1 from information_schema.columns
                    where table_name = r.t and column_name = 'school_id' and is_nullable = 'NO'),
      format('%s.school_id is required', r.t);
  end loop;

  assert (select count(*) from school_members where school_id = v_school) = 3, 'every login joins the school';
  assert (select role from school_members where user_id = '00000000-0000-0000-0000-000000000001') = 'owner',
    'the owner stays the owner';
  assert (select role from school_members where user_id = '00000000-0000-0000-0000-000000000002') = 'teacher',
    'a teacher stays a teacher';
  assert (select count(*) from invoices where status = 'paid') = 1 and (select count(*) from payouts) = 1,
    'paid invoices and payouts are kept as they were';
end $$;

\echo '0022_schools_test: OK'
