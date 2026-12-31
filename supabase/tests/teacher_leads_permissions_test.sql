\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into teachers (name, payout_percentage, profile_id) values
  ('Ana', 50, '00000000-0000-0000-0000-000000000002'),
  ('Rui', 50, '00000000-0000-0000-0000-000000000003');
insert into students (name) values ('Bia');
insert into leads (name, phone, instrument_id, teacher_id, trial_class_at)
select 'Dani', '85999990000', 1, t.id, now() from teachers t where t.name = 'Ana';
insert into leads (name, phone, instrument_id, teacher_id, trial_class_at)
select 'Edu', '85999991111', 1, t.id, now() from teachers t where t.name = 'Rui';

create temp table ids as
select (select id from teachers where name = 'Ana') as ana, (select id from teachers where name = 'Rui') as rui,
       (select id from leads where name = 'Dani') as dani, (select id from leads where name = 'Edu') as edu,
       (select id from students where name = 'Bia') as bia;
grant select on ids to authenticated;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from leads) = 1, 'Ana sees only her own lead';
  begin
    insert into leads (name, teacher_id, trial_class_at) select 'Novo', ana, now() from ids;
    raise exception 'expected a teacher not to create leads by default';
  exception when insufficient_privilege then null;
  end;
  update leads set status = 'attended' where name = 'Dani';
  assert (select status from leads where name = 'Dani') = 'attended', 'a teacher records the result of her own lead';
  begin
    update leads set name = 'Dani Souza' where name = 'Dani';
    raise exception 'expected a teacher not to edit the lead details by default';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
  begin
    update leads set status = 'enrolled' where name = 'Dani';
    raise exception 'expected a teacher not to convert a lead by default';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
  begin
    delete from leads where name = 'Dani';
    assert (select count(*) from leads where name = 'Dani') = 1, 'a teacher deletes no lead';
  exception when insufficient_privilege then null;
  end;
end $$;

do $$
begin
  begin
    update leads set phone = '1' where name = 'Dani';
    raise exception 'expected the result switch not to cover the phone';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
  begin
    update leads set student_id = (select bia from ids) where name = 'Dani';
    raise exception 'expected the result switch not to cover the student';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('leads_manage', true), ('trial_result', false);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_lead bigint;
begin
  insert into leads (name, teacher_id, trial_class_at, status, student_id)
  select 'Novo', ana, now(), 'attended', bia from ids
  returning id into v_lead;
  assert (select status from leads where id = v_lead) = 'scheduled', 'a lead created by a teacher starts scheduled, without a student';
  assert (select student_id from leads where id = v_lead) is null, 'a lead created by a teacher has no student yet';
  begin
    insert into leads (name, teacher_id, trial_class_at) select 'Alheio', rui, now() from ids;
    raise exception 'expected a teacher not to create a lead for another teacher';
  exception when insufficient_privilege then null;
  end;
  update leads set name = 'Novo Nome', phone = '85988880000' where id = v_lead;
  assert (select name from leads where id = v_lead) = 'Novo Nome', 'with the switch a teacher edits her own lead';
  begin
    update leads set teacher_id = (select rui from ids) where id = v_lead;
    raise exception 'expected a teacher not to hand a lead to another teacher';
  exception when insufficient_privilege then null;
  end;
  begin
    update leads set status = 'dropped' where id = v_lead;
    raise exception 'expected the result to need its own switch';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
  update leads set status = 'enrolled', student_id = (select bia from ids) where id = v_lead;
  assert (select status from leads where id = v_lead) = 'enrolled', 'with the switch a teacher converts her own lead';
  begin
    update leads set status = 'attended' where id = v_lead;
    raise exception 'expected a converted lead to be locked';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
  update leads set name = 'Tentativa' where name = 'Edu';
  assert (select count(*) from leads where name = 'Tentativa') = 0, 'a teacher edits no lead of another teacher';
end $$;

\echo 'teacher_leads_permissions_test: OK'
