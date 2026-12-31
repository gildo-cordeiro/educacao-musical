\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into guardians (name, phone, cpf) values ('Mãe da Bia', '11999990000', '12345678909'), ('Pai do Caio', '11999991111', '98765432100');
insert into students (name, guardian_id) values
  ('Bia', (select id from guardians where name = 'Mãe da Bia')),
  ('Caio', (select id from guardians where name = 'Pai do Caio'));
insert into teachers (name, payout_percentage, profile_id) values
  ('Ana', 50, '00000000-0000-0000-0000-000000000002'),
  ('Rui', 50, '00000000-0000-0000-0000-000000000003');
insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
select s.id, 1, t.id, 1, 200, current_date, 10 from students s join teachers t on t.name = 'Ana' where s.name = 'Bia';

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from students) = 1, 'Ana sees only her own student by default';
  assert (select count(*) from teacher_guardians) = 1 and (select count(*) from guardians) = 0, 'her guardian only through the view, never the cpf';
  begin
    insert into students (name) values ('Dani');
    raise exception 'expected a teacher not to create students by default';
  exception when insufficient_privilege then null;
  end;
  delete from students where name = 'Bia';
  assert (select count(*) from students) = 1, 'a teacher deletes nothing by default';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('students_view_others', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from students) = 2, 'Ana sees every student once released';
  assert (select count(*) from teacher_guardians) = 2, 'and every guardian, without the cpf';
  assert (select count(*) from guardians) = 0, 'the cpf stays closed';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update teacher_permissions set enabled = false where permission = 'students_view_others';
insert into teacher_permissions (permission, enabled) values ('students_manage', true), ('guardian_cpf_view', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_guardian bigint;
begin
  insert into guardians (name, phone, cpf) values ('Mãe da Dani', '11999992222', '11144477735') returning id into v_guardian;
  insert into students (name, guardian_id) values ('Dani', v_guardian);
  assert (select count(*) from students) = 3, 'Ana creates a student and sees all of them while she can manage';
  update students set name = 'Daniela' where name = 'Dani';
  assert exists (select 1 from students where name = 'Daniela');
  update guardians set phone = '11888880000' where id = v_guardian;
  assert (select phone from guardians where id = v_guardian) = '11888880000';
  assert (select count(*) from guardians where cpf is not null) = 3, 'with the cpf switch Ana reads the cpf';
  delete from students where name = 'Daniela';
  assert exists (select 1 from students where name = 'Daniela'), 'deleting still needs its own switch';
end $$;

do $$
declare
  v_guardian bigint;
begin
  select id into v_guardian from guardians where name = 'Pai do Caio';
  update guardians set cpf = '00000000000' where id = v_guardian;
  assert (select cpf from guardians where id = v_guardian) = '00000000000', 'with the cpf switch the write goes through';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update teacher_permissions set enabled = false where permission = 'guardian_cpf_view';
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_guardian bigint;
  v_new bigint;
begin
  select id into v_guardian from guardians where name = 'Pai do Caio';
  update guardians set cpf = '11111111111', phone = '11777770000' where id = v_guardian;
  assert (select phone from guardians where id = v_guardian) = '11777770000', 'the phone changes';
  assert (select cpf from guardians where id = v_guardian) = '00000000000', 'but the cpf is kept without the switch';
  insert into guardians (name, cpf) values ('Sem CPF', '22222222222') returning id into v_new;
  assert (select cpf from guardians where id = v_new) is null, 'a new guardian gets no cpf without the switch';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('students_delete', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  delete from students where name = 'Daniela';
  assert not exists (select 1 from students where name = 'Daniela'), 'deleted once released';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into slots (teacher_id, room_id, weekday, start_time)
select t.id, 1, 1, '10:00' from teachers t where t.name = 'Rui';
insert into lessons (slot_id, date, status, teacher_id, room_id, start_time)
select id, current_date, 'held', teacher_id, room_id, start_time from slots;
insert into attendance (lesson_id, student_id, status)
select l.id, s.id, 'present' from lessons l, students s where s.name = 'Caio' and l.teacher_id = (select id from teachers where name = 'Rui');
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  begin
    delete from students where name = 'Caio';
    raise exception 'expected the history rule to block the delete';
  exception when raise_exception then
    assert sqlerrm like 'Este aluno tem mensalidade paga ou presença marcada%', 'the history of another teacher still blocks the delete: ' || sqlerrm;
  end;
  assert exists (select 1 from students where name = 'Caio');
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';

do $$
begin
  assert (select count(*) from students) = 2 and (select count(*) from guardians) = 3,
    'the switches are for every teacher of the school: Rui sees everything too';
end $$;

\echo 'teacher_students_permissions_test: OK'
