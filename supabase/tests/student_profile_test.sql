\set ON_ERROR_STOP 1

-- What the student profile screen reads, seen by each role (issue #16).
insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'beto@test', null);
insert into teachers (name, profile_id) values
  ('Ana', '00000000-0000-0000-0000-000000000002'), ('Beto', '00000000-0000-0000-0000-000000000003');
insert into guardians (name, cpf) values ('Carla', '123');
insert into students (name, special_needs, guardian_id) values
  ('Bia', 'TDAH', (select id from guardians)), ('Caio', 'Asma', null);

insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day, status)
select s.id, 1, t.id, 1, 60, 10, st::enrollment_status
  from (values ('Bia', 'Ana', 'active'), ('Bia', 'Beto', 'ended'), ('Caio', 'Beto', 'active')) v(sn, tn, st)
  join students s on s.name = v.sn join teachers t on t.name = v.tn;
insert into slots (teacher_id, room_id, weekday, start_time)
select id, 1, 1, '14:00' from teachers where name = 'Ana';
insert into slots (teacher_id, room_id, weekday, start_time)
select id, 2, 1, '14:00' from teachers where name = 'Beto';
insert into lessons (slot_id, date, report, teacher_id, room_id, start_time)
select id, '2026-11-02', 'Relatório ' || teacher_id, teacher_id, room_id, start_time from slots;
insert into attendance (lesson_id, student_id) select l.id, s.id from lessons l, students s where s.name = 'Bia';
insert into invoices (enrollment_id, reference_month, due_date, amount)
select id, '2026-11-01', '2026-11-10', 60 from enrollments
on conflict do nothing;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare v_bia bigint := (select id from students where name = 'Bia');
begin
  assert (select special_needs from students where id = v_bia) = 'TDAH', 'a teacher of the student sees special needs';
  assert (select count(*) from students) = 1, 'a teacher sees only their own students';
  assert (select name from teacher_guardians) = 'Carla', 'a teacher sees the guardian';
  assert (select count(*) from teacher_enrollments where student_id = v_bia) = 1, 'only the teacher''s own enrollment';
  assert (select count(*) from attendance where student_id = v_bia) = 1, 'only lessons in the teacher''s slots';
  assert (select count(*) from invoices_with_status) = 0, 'no monthly fees for teachers';
end $$;

-- Beto taught Bia before; with that enrollment ended, her row and health data are hidden from him.
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';

do $$
begin
  assert not exists (select 1 from students where name = 'Bia'), 'a past teacher no longer sees the student';
  assert not exists (select 1 from teacher_guardians), 'nor the guardian';
  assert (select count(*) from students) = 1, 'Beto still sees Caio';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare v_bia bigint := (select id from students where name = 'Bia');
begin
  assert (select count(*) from enrollments where student_id = v_bia) = 2, 'the owner sees every enrollment';
  assert (select count(*) from attendance where student_id = v_bia) = 2, 'and every lesson';
  assert (select count(distinct i.enrollment_id) from invoices_with_status i
            join enrollments e on e.id = i.enrollment_id where e.student_id = v_bia) = 2, 'and the monthly fees';
end $$;

\echo 'student_profile_test: OK'
