\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'beto@test', null);
insert into teachers (name, profile_id) values
  ('Ana', '00000000-0000-0000-0000-000000000002'),
  ('Beto', '00000000-0000-0000-0000-000000000003');
insert into students (name) values ('Carla');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

insert into leads (name, phone, instrument_id, trial_class_at, teacher_id)
select 'Carla', '84999990000', 1, now() + interval '1 day', id from teachers where name = 'Ana';
insert into leads (name, trial_class_at, teacher_id)
select 'Davi', now() + interval '2 days', id from teachers where name = 'Beto';

do $$
begin
  begin
    update leads set status = 'enrolled' where name = 'Davi';
    raise exception 'expected enrolled without a student to fail';
  exception when check_violation then null;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from leads) = 1, 'a teacher sees only their own trial classes';
  assert (select name from leads) = 'Carla', 'Ana sees Carla';

  update leads set status = 'attended' where name = 'Carla';
  assert (select status from leads where name = 'Carla') = 'attended', 'teacher records the result';

  update leads set status = 'attended' where name = 'Davi';

  begin
    update leads set trial_class_at = now() + interval '3 days' where name = 'Carla';
    raise exception 'expected teacher to be blocked from rescheduling';
  exception when raise_exception then
    if sqlerrm not like 'O administrador não liberou%' then raise; end if;
  end;

  begin
    update leads set teacher_id = (select id from teachers where name = 'Ana') + 1 where name = 'Carla';
    raise exception 'expected teacher to be blocked from handing the lead over';
  exception when raise_exception then
    if sqlerrm not like 'O administrador não liberou%' then raise; end if;
  end;

  begin
    update leads set status = 'enrolled' where name = 'Carla';
    raise exception 'expected teacher to be blocked from enrolling';
  exception when raise_exception then
    if sqlerrm not like 'O administrador não liberou%' then raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert (select status from leads where name = 'Davi') = 'scheduled', 'Ana cannot touch Beto''s lead';

  update leads set status = 'enrolled', student_id = (select id from students where name = 'Carla')
   where name = 'Carla';
  assert (select status from leads where name = 'Carla') = 'enrolled', 'owner converts the lead';
end $$;

\echo 'leads_test: OK'
