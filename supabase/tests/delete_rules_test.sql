\set ON_ERROR_STOP 1

-- The owner deletes records made by mistake; anything with history must be deactivated instead (ADR 0032).

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, profile_id) values
  ('Ana', '00000000-0000-0000-0000-000000000002'), ('Beto', null), ('Carla', null);
insert into guardians (name, cpf) values ('Mãe da Bia', '111'), ('Mãe de Caio e Gil', '222');
insert into students (name, guardian_id) values
  ('Bia', (select id from guardians where cpf = '111')), ('Caio', (select id from guardians where cpf = '222')),
  ('Duda', null), ('Eva', null), ('Fábio', null), ('Gil', (select id from guardians where cpf = '222'));
insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day)
select s.id, 1, (select id from teachers where name = 'Beto'), 1, 60, 10
  from students s where s.name in ('Bia', 'Caio', 'Fábio');
do $$ begin perform generate_invoices(current_date); end $$;
update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix'
 where enrollment_id = (select e.id from enrollments e join students s on s.id = e.student_id where s.name = 'Caio');
-- Fábio's payment was undone after his teacher was paid: the invoice is open again, the payout stays.
update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix'
 where enrollment_id = (select e.id from enrollments e join students s on s.id = e.student_id where s.name = 'Fábio');
update payouts set status = 'paid', paid_on = current_date;
update invoices set status = 'open', paid_on = null, payment_method = null
 where enrollment_id = (select e.id from enrollments e join students s on s.id = e.student_id where s.name = 'Fábio');
insert into slots (teacher_id, room_id, weekday, start_time) values
  ((select id from teachers where name = 'Beto'), 1, 1, '10:00'),
  ((select id from teachers where name = 'Beto'), 1, 2, '10:00'),
  ((select id from teachers where name = 'Beto'), 1, 3, '10:00');
insert into enrollment_slots
select e.id, s.id from enrollments e, slots s
 where s.weekday = 3 and e.student_id = (select id from students where name = 'Caio');
insert into lessons (slot_id, date, status, teacher_id, room_id, start_time)
select id, current_date - weekday, case weekday when 1 then 'scheduled' else 'held' end::lesson_status,
       teacher_id, room_id, start_time
  from slots;
insert into attendance (lesson_id, student_id, status)
select l.id, s.id, null from lessons l, students s where l.status = 'scheduled' and s.name = 'Bia';
insert into attendance (lesson_id, student_id, status)
select l.id, s.id, 'present' from lessons l, students s where l.status = 'held' and s.name = 'Duda';
insert into leads (name, student_id, status) select 'Eva', id, 'enrolled' from students where name = 'Eva';
insert into instruments (name) values ('Cavaquinho');

set role authenticated;

create function pg_temp.expect_error(p_sql text, p_message text) returns void
language plpgsql as $$
begin
  execute p_sql;
  raise exception 'expected to fail: %', p_sql;
exception when others then
  if sqlerrm not like p_message then
    raise exception 'wrong error for %: %', p_sql, sqlerrm;
  end if;
end $$;

create function pg_temp.affected(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

-- A teacher deletes nothing: not students, enrollments, lessons nor slots.
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert pg_temp.affected('delete from students') = 0, 'a teacher cannot delete students';
  assert pg_temp.affected('delete from enrollments') = 0, 'a teacher cannot delete enrollments';
  assert pg_temp.affected('delete from lessons') = 0, 'a teacher cannot delete lessons';
  assert pg_temp.affected('delete from slots') = 0, 'a teacher cannot delete slots';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  perform pg_temp.expect_error($q$delete from students where name = 'Caio'$q$, '%mensalidade paga%');
  perform pg_temp.expect_error(
    $q$delete from enrollments where student_id = (select id from students where name = 'Caio')$q$,
    '%mensalidade paga%');
  perform pg_temp.expect_error($q$delete from students where name = 'Duda'$q$, '%presença marcada%');
  perform pg_temp.expect_error($q$delete from students where name = 'Fábio'$q$, '%mensalidade paga%');
  perform pg_temp.expect_error(
    $q$delete from enrollments where student_id = (select id from students where name = 'Fábio')$q$,
    '%mensalidade paga%');
  perform pg_temp.expect_error($q$delete from students where name = 'Eva'$q$, '%interessado%');

  -- Bia only has an open invoice and an unmarked attendance: they go with her.
  delete from students where name = 'Bia';
  assert not exists (select 1 from enrollments e where not exists (select 1 from students s where s.id = e.student_id)),
    'deleting a student takes her enrollments';
  assert not exists (select 1 from invoices i join enrollments e on e.id = i.enrollment_id
                      join students s on s.id = e.student_id where s.name = 'Bia'), 'her open invoice goes too';
  assert not exists (select 1 from guardians where cpf = '111'), 'a guardian with no student left is deleted';
  assert exists (select 1 from guardians where cpf = '222'), 'a guardian of other students stays';

  delete from leads where name = 'Eva';
  delete from students where name = 'Eva';
  assert not exists (select 1 from students where name = 'Eva'), 'a student is deleted once her lead is gone';

  perform pg_temp.expect_error($q$delete from teachers where name = 'Ana'$q$, '%acesso ao app%');
  perform pg_temp.expect_error($q$delete from teachers where name = 'Beto'$q$, '%foreign key%');
  delete from teachers where name = 'Carla';
  assert not exists (select 1 from teachers where name = 'Carla'), 'a teacher with no history is deleted';

  -- The slot with only an untouched lesson goes; the one with a held lesson stays.
  delete from slots where weekday = 1;
  assert not exists (select 1 from slots where weekday = 1), 'a slot with only untouched lessons is deleted';
  perform pg_temp.expect_error('delete from slots where weekday = 2', '%foreign key%');
  perform pg_temp.expect_error('delete from slots where weekday = 3', '%alunos matriculados%');

  perform pg_temp.expect_error('delete from instruments where id = 1', '%foreign key%');
  delete from instruments where name = 'Cavaquinho';
  assert not exists (select 1 from instruments where name = 'Cavaquinho'), 'an unused instrument is deleted';
end $$;

\echo 'delete_rules_test: OK'
