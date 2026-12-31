\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into teachers (name, payout_percentage, profile_id) values
  ('Ana', 50, '00000000-0000-0000-0000-000000000002'),
  ('Rui', 60, '00000000-0000-0000-0000-000000000003');
insert into students (name) values ('Bia'), ('Caio');
insert into lessons (date, teacher_id, room_id, start_time)
select current_date + 3, t.id, 1, '10:00' from teachers t;

create temp table ids as
select (select id from lessons where teacher_id = (select id from teachers where name = 'Ana')) as ana_lesson,
       (select id from lessons where teacher_id = (select id from teachers where name = 'Rui')) as rui_lesson,
       (select id from teachers where name = 'Rui') as rui;
grant select on ids to authenticated;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from lessons) = 1, 'a teacher sees only their own lessons by default';
  assert teacher_name_of((select rui from ids)) is null, 'a teacher does not learn the name of another teacher by default';
  begin
    update lessons set status = 'cancelled' where id = (select ana_lesson from ids);
    raise exception 'expected cancelling to need its switch';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('agenda_view_others', true), ('lessons_cancel', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from lessons) = 2, 'with the switch a teacher sees the agenda of the others';
  assert teacher_name_of((select rui from ids)) = 'Rui', 'with the switch a teacher reads the name of another teacher';
  assert (select count(*) from teachers) = 1, 'the switch does not open the teachers table';
  update lessons set status = 'cancelled' where id = (select ana_lesson from ids);
  assert (select status from lessons where id = (select ana_lesson from ids)) = 'cancelled', 'with the switch a teacher cancels their own lesson';
  update lessons set status = 'cancelled' where id = (select rui_lesson from ids);
  assert (select status from lessons where id = (select rui_lesson from ids)) <> 'cancelled', 'a teacher never cancels the lesson of another teacher';
  begin
    update lessons set start_time = '08:00' where id = (select ana_lesson from ids);
    raise exception 'expected a teacher not to change the time of a lesson';
  exception when raise_exception then
    assert sqlerrm like 'Só o dono pode mudar%', sqlerrm;
  end;
  begin
    delete from lessons where id = (select ana_lesson from ids);
    assert (select count(*) from lessons where id = (select ana_lesson from ids)) = 1, 'a teacher deletes no lesson';
  exception when insufficient_privilege then null;
  end;
end $$;

\echo 'teacher_agenda_permissions_test: OK'
