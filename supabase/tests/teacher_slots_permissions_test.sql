\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into teachers (name, payout_percentage, profile_id) values
  ('Ana', 50, '00000000-0000-0000-0000-000000000002'),
  ('Rui', 50, '00000000-0000-0000-0000-000000000003');
insert into students (name) values ('Bia');
insert into slots (teacher_id, room_id, weekday, start_time) values
  ((select id from teachers where name = 'Ana'), 1, 1, '10:00'),
  ((select id from teachers where name = 'Rui'), 2, 1, '10:00');
insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
select s.id, 1, t.id, 1, 200, current_date, 10 from students s, teachers t where s.name = 'Bia' and t.name = 'Ana';
insert into enrollment_slots (enrollment_id, slot_id)
select e.id, sl.id from enrollments e, slots sl where sl.teacher_id = e.teacher_id;

insert into lessons (slot_id, date, teacher_id, room_id, start_time)
select sl.id, current_date + 7, sl.teacher_id, sl.room_id, sl.start_time from slots sl;

create temp table ids as
select (select id from teachers where name = 'Ana') as ana, (select id from teachers where name = 'Rui') as rui,
       (select id from slots where teacher_id = (select id from teachers where name = 'Ana')) as ana_slot,
       (select id from slots where teacher_id = (select id from teachers where name = 'Rui')) as rui_slot;
grant select on ids to authenticated;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  begin
    insert into slots (teacher_id, room_id, weekday, start_time) select ana, 1, 2, '10:00' from ids;
    raise exception 'expected a teacher not to create slots by default';
  exception when insufficient_privilege then null;
  end;
  update slots set start_time = '11:00' where id = (select ana_slot from ids);
  assert (select start_time from slots where id = (select ana_slot from ids)) = '10:00', 'a teacher edits no slot by default';
  assert slot_taken_spots((select rui_slot from ids), 0) = 0, 'a teacher counts nothing in the slot of another teacher';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('slots_manage', true), ('agenda_view_others', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_slot bigint;
begin
  insert into slots (teacher_id, room_id, weekday, start_time) select ana, 1, 2, '10:00' from ids returning id into v_slot;
  update slots set start_time = '11:00' where id = v_slot;
  assert (select start_time from slots where id = v_slot) = '11:00', 'with the switch a teacher edits their own slot';
  delete from slots where id = v_slot;
  assert (select count(*) from slots where id = v_slot) = 0, 'with the switch a teacher deletes their own empty slot';
  assert slot_taken_spots((select ana_slot from ids), 0) = 1, 'the teacher counts the students of their own slot';
  begin
    delete from slots where id = (select ana_slot from ids);
    raise exception 'expected a slot with students not to be deleted';
  exception when raise_exception then
    assert sqlerrm like 'Este horário tem alunos%', sqlerrm;
  end;
  begin
    insert into slots (teacher_id, room_id, weekday, start_time) select rui, 1, 3, '10:00' from ids;
    raise exception 'expected a teacher not to create a slot for another teacher';
  exception when insufficient_privilege then null;
  end;
  begin
    update slots set teacher_id = (select rui from ids) where id = (select ana_slot from ids);
    raise exception 'expected a teacher not to hand a slot to another teacher';
  exception when insufficient_privilege then null;
  end;
  assert (select count(*) from slots where id = (select rui_slot from ids)) = 1, 'the teacher sees the slot of another teacher with the agenda switch';
  update slots set start_time = '12:00' where id = (select rui_slot from ids);
  assert (select count(*) from slots where start_time = '12:00') = 0, 'a teacher edits no slot of another teacher';
  delete from slots where id = (select rui_slot from ids);
  assert (select count(*) from slots where id = (select rui_slot from ids)) = 1, 'a teacher deletes no slot of another teacher';
  assert slot_taken_spots((select rui_slot from ids), 0) = 0, 'a teacher counts nothing in the slot of another teacher';
  assert clear_untouched_lessons_of_slot((select rui_slot from ids), null) = 0, 'a teacher clears no lesson of the slot of another teacher';
  assert clear_untouched_lessons_of_slot((select ana_slot from ids), null) = 1, 'a teacher clears the untouched lessons of their own slot';
end $$;

\echo 'teacher_slots_permissions_test: OK'
