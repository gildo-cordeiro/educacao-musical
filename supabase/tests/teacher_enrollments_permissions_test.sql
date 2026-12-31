\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into teachers (name, payout_percentage, profile_id) values
  ('Ana', 50, '00000000-0000-0000-0000-000000000002'),
  ('Rui', 50, '00000000-0000-0000-0000-000000000003');
insert into students (name) values ('Bia'), ('Caio');
insert into slots (teacher_id, room_id, weekday, start_time) values
  ((select id from teachers where name = 'Ana'), 1, 1, '10:00'),
  ((select id from teachers where name = 'Rui'), 2, 1, '10:00');
insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
select s.id, 1, t.id, 1, 200, current_date, 10 from students s, teachers t where s.name = 'Caio' and t.name = 'Rui';
insert into enrollment_slots (enrollment_id, slot_id)
select e.id, sl.id from enrollments e, slots sl where sl.teacher_id = e.teacher_id;

create temp table ids as
select (select id from students where name = 'Bia') as bia, (select id from students where name = 'Caio') as caio,
       (select id from teachers where name = 'Ana') as ana, (select id from teachers where name = 'Rui') as rui,
       (select id from slots where teacher_id = (select id from teachers where name = 'Rui')) as rui_slot;
grant select on ids to authenticated;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from enrollments) = 0, 'a teacher reads no enrollment table row by default';
  begin
    insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
    select bia, 1, ana, 1, 100, current_date, 10 from ids;
    raise exception 'expected a teacher not to create enrollments by default';
  exception when insufficient_privilege then null;
  end;
  assert (select count(*) from student_booked_spans((select caio from ids), 1, 0)) = 0,
    'a teacher without the enrollment switch learns nothing about a student''s bookings';
  begin
    update slots set capacity = 5 where teacher_id = (select id from teachers where name = 'Ana');
    assert (select capacity from slots where teacher_id = (select id from teachers where name = 'Ana')) <> 5, 'a teacher edits no slot by default';
  exception when raise_exception then null;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('enrollments_manage', true), ('students_manage', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_enrollment bigint;
begin
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
  select bia, 1, ana, 1, 100, current_date, 10 from ids
  returning id into v_enrollment;
  insert into enrollment_slots (enrollment_id, slot_id) select v_enrollment, id from slots where teacher_id = (select id from teachers where name = 'Ana');
  assert (select count(*) from enrollments) = 1, 'Ana sees only her own enrollment';
  assert (select count(*) from student_booked_spans((select caio from ids), 1, 0)) = 1,
    'with the switch the clash check sees the booking of a student with another teacher';
  assert (select monthly_fee from enrollments where id = v_enrollment) = (select case i.price_tier when 'drums' then p.drums_price else p.standard_price end from plans p, instruments i where p.id = 1 and i.id = 1), 'a teacher without the fee switch gets the plan price, not the typed 100';
  update enrollments set monthly_fee = 1 where id = v_enrollment;
  assert (select monthly_fee from enrollments where id = v_enrollment) <> 1, 'and cannot change it';
  begin
    update enrollments set status = 'ended' where id = v_enrollment;
    raise exception 'expected ending to need its own switch';
  exception when raise_exception then
    assert sqlerrm = 'O administrador não liberou isso para o seu perfil.', sqlerrm;
  end;
  begin
    insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
    select bia, 1, rui, 1, 100, current_date, 10 from ids;
    raise exception 'expected a teacher not to enroll with another teacher';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into enrollment_slots (enrollment_id, slot_id) select v_enrollment, rui_slot from ids;
    raise exception 'expected a teacher not to book another teacher''s slot';
  exception when insufficient_privilege then null;
  end;
  perform 1 from slots where teacher_id = (select id from teachers where name = 'Ana') for update;
  begin
    update slots set capacity = 5 where teacher_id = (select id from teachers where name = 'Ana');
    raise exception 'expected the slot trigger to refuse a change';
  exception when raise_exception then
    assert sqlerrm = 'Só o administrador muda os horários.', sqlerrm;
  end;
  delete from enrollments where id = v_enrollment;
  assert exists (select 1 from enrollments where id = v_enrollment), 'deleting needs its own switch';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('enrollments_end_delete', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  update enrollments set status = 'ended';
  assert (select status from enrollments) = 'ended', 'ending an own enrollment';
  assert (select count(*) from students where name = 'Bia') = 1, 'the student of an ended own enrollment stays visible';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update enrollments set status = 'active' where teacher_id = (select ana from ids);
do $$ begin perform generate_invoices(current_date); end $$;
update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix'
 where enrollment_id in (select id from enrollments where teacher_id = (select ana from ids));
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  begin
    delete from enrollment_slots where enrollment_id = (select id from enrollments);
    delete from enrollments;
    raise exception 'expected the history rule to block the delete';
  exception when raise_exception then
    assert sqlerrm like 'Esta matrícula tem mensalidade paga%', 'a paid enrollment of a teacher is never deleted: ' || sqlerrm;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert (select count(*) from enrollments) = 2, 'the administrator sees both enrollments and nothing was lost';
  assert (select count(*) from invoices) >= 1 and (select count(*) from payouts) >= 1, 'the paid invoice and its payout are still there';
end $$;

\echo 'teacher_enrollments_permissions_test: OK'
