\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, profile_id) values
  ('Ana', '00000000-0000-0000-0000-000000000002'), ('Beto', null);
insert into students (name) values ('Bia'), ('Caio'), ('Duda');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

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

do $$
declare
  v_ana bigint := (select id from teachers where name = 'Ana');
  v_beto bigint := (select id from teachers where name = 'Beto');
  v_bia bigint := (select id from students where name = 'Bia');
  v_caio bigint := (select id from students where name = 'Caio');
  v_duda bigint := (select id from students where name = 'Duda');
  v_start bigint := (select id from plans where name = 'Start');
  v_comfort bigint := (select id from plans where name = 'Comfort');
  v_mon bigint; v_wed bigint; v_group bigint; v_beto_slot bigint; v_e1 bigint; v_e2 bigint;
begin
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_ana, 1, 1, '14:00') returning id into v_mon;
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_ana, 1, 3, '14:00') returning id into v_wed;
  insert into slots (teacher_id, room_id, weekday, start_time, kind, capacity)
  values (v_ana, 2, 2, '18:00', 'group', 2) returning id into v_group;
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_beto, 2, 1, '14:00') returning id into v_beto_slot;

  perform pg_temp.expect_error(format(
    $q$insert into slots (teacher_id, room_id, weekday, start_time) values (%s, 1, 1, '14:30')$q$, v_beto),
    '%slots_room_conflict%');
  perform pg_temp.expect_error(format(
    $q$insert into slots (teacher_id, room_id, weekday, start_time) values (%s, 3, 1, '13:30')$q$, v_ana),
    '%slots_teacher_conflict%');
  perform pg_temp.expect_error(format(
    $q$insert into slots (teacher_id, room_id, weekday, start_time, capacity) values (%s, 3, 5, '10:00', 3)$q$, v_ana),
    '%slots_capacity_matches_kind%');
  -- An inactive slot frees its room and time.
  update slots set active = false where id = v_beto_slot;
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_beto, 1, 1, '15:00');
  update slots set active = true where id = v_beto_slot;

  perform pg_temp.expect_error(format(
    'select save_enrollment(null, %s, 1, %s, %s, 140, current_date, 10, ''active'', array[%s])',
    v_bia, v_ana, v_comfort, v_mon), '%escolha 2 horário(s)%');
  perform pg_temp.expect_error(format(
    'select save_enrollment(null, %s, 1, %s, %s, 70, current_date, 10, ''active'', array[%s])',
    v_bia, v_ana, v_start, v_beto_slot), '%de outro professor%');

  v_e1 := save_enrollment(null, v_bia, 1, v_ana, v_comfort, 140, current_date, 10, 'active', array[v_mon, v_wed]);
  assert (select count(*) from enrollment_slots where enrollment_id = v_e1) = 2, 'both slots are linked';
  assert (select count(*) from invoices where enrollment_id = v_e1) = 1, 'the first invoice is still created';

  perform pg_temp.expect_error(format(
    'select save_enrollment(null, %s, 1, %s, %s, 70, current_date, 10, ''active'', array[%s])',
    v_caio, v_ana, v_start, v_mon), '%segunda às 14:00 já está cheio%');
  perform pg_temp.expect_error(format(
    'select save_enrollment(null, %s, 3, %s, %s, 70, current_date, 10, ''active'', array[%s])',
    v_bia, v_beto, v_start, v_beto_slot), '%já tem outra aula nesse horário%');

  -- Editing keeps the enrollment's own spots and can swap them.
  perform save_enrollment(v_e1, v_bia, 1, v_ana, v_comfort, 150, current_date, 10, 'active', array[v_mon, v_group]);
  assert (select array_agg(slot_id order by slot_id) from enrollment_slots where enrollment_id = v_e1)
       = array[v_mon, v_group], 'slots are replaced on edit';

  v_e2 := save_enrollment(null, v_caio, 1, v_ana, v_start, 60, current_date, 10, 'active', array[v_group]);
  perform pg_temp.expect_error(format(
    'select save_enrollment(null, %s, 1, %s, %s, 60, current_date, 10, ''active'', array[%s])',
    v_duda, v_ana, v_start, v_group), '%já está cheio%');

  perform pg_temp.expect_error(format('update slots set capacity = 1, kind = ''individual'' where id = %s', v_group),
    '%já tem 2 alunos%');
  perform pg_temp.expect_error(format('update slots set active = false where id = %s', v_mon), '%antes de desativar%');
  perform pg_temp.expect_error(format('update slots set teacher_id = %s where id = %s', v_beto, v_mon),
    '%trocar o professor%');
  perform pg_temp.expect_error(format('delete from slots where id = %s', v_mon), '%tire-os nas matrículas%');
  perform pg_temp.expect_error(format('update enrollments set teacher_id = %s where id = %s', v_beto, v_e1),
    '%de outro professor%');

  -- Ending an enrollment frees its spot without asking for slots.
  update enrollments set status = 'ended' where id = v_e2;
  perform save_enrollment(null, v_duda, 1, v_ana, v_start, 60, current_date, 10, 'active', array[v_group]);
  -- Reactivating outside save_enrollment still re-checks the kept slots.
  perform pg_temp.expect_error(format('update enrollments set status = ''active'' where id = %s', v_e2), '%já está cheio%');
  update slots set capacity = 3 where id = v_group;
  update enrollments set status = 'active' where id = v_e2;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare v_rows int;
begin
  assert (select count(*) from slots) = 3, 'a teacher sees only their own slots';
  assert (select count(*) from enrollment_slots) = 4, 'a teacher sees the links of their own slots';
  update slots set capacity = 5;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher cannot change slots';
  begin
    perform save_enrollment(null, 1, 1, 1, 1, 70, current_date, 10, 'active', '{}');
    raise exception 'expected a teacher to be refused';
  exception when raise_exception then
    if sqlerrm not like 'Só o dono%' then raise; end if;
  end;
end $$;

\echo 'slots_test: OK'
