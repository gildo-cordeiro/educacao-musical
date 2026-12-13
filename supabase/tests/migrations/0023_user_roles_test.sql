\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'gildo@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'juliano@test', null);

update profiles set role = 'owner' where id = '00000000-0000-0000-0000-000000000003';
insert into teachers (profile_id, name) values
  ('00000000-0000-0000-0000-000000000001', 'Gildo'),
  ('00000000-0000-0000-0000-000000000002', 'Ana');

\ir ../../migrations/0023_user_roles.sql

do $$
declare
  v_school bigint := (select id from schools);
begin
  assert to_regclass('school_members') is null and to_regclass('user_roles') is not null, 'the table is renamed';
  assert (select array_agg(role::text order by role) from user_roles where user_id = '00000000-0000-0000-0000-000000000001')
    = '{owner,teacher}', 'an administrator linked to a teacher also gets the teacher role';
  assert (select array_agg(role::text) from user_roles where user_id = '00000000-0000-0000-0000-000000000002') = '{teacher}',
    'a teacher keeps one role';
  assert (select array_agg(role::text) from user_roles where user_id = '00000000-0000-0000-0000-000000000003') = '{owner}',
    'an administrator who does not teach keeps one role';
  assert (select bool_and(school_id = v_school and left_at is null) from user_roles), 'every role stays active in the school';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert current_school_id() = (select id from schools), 'a login with two roles is still in its school';
  assert (select count(*) from user_roles) = 2, 'and reads both of its roles';
end $$;

\echo '0023_user_roles_test: OK'
