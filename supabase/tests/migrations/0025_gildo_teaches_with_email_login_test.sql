\set ON_ERROR_STOP 1

insert into auth.users values
  ('2e7db580-0199-44f7-ae0e-eb76a1afafaf', 'gildo@test', null),
  ('00000000-0000-0000-0000-000000000002', '5584991044155@tel.invalid', null);
insert into teachers (profile_id, name, payout_percentage) values ('00000000-0000-0000-0000-000000000002', 'gildo', 50);

\ir ../../migrations/0025_gildo_teaches_with_email_login.sql

do $$
begin
  assert (select profile_id from teachers where name = 'gildo') = '2e7db580-0199-44f7-ae0e-eb76a1afafaf',
    'the teacher moves to the e-mail login';
  assert (select array_agg(role::text order by role) from user_roles
           where user_id = '2e7db580-0199-44f7-ae0e-eb76a1afafaf' and left_at is null) = '{owner,teacher}',
    'the e-mail login is administrator and teacher';
  assert not exists (select 1 from user_roles where user_id = '00000000-0000-0000-0000-000000000002' and left_at is null),
    'the phone login has no active role';
  assert exists (select 1 from user_roles where user_id = '00000000-0000-0000-0000-000000000002' and role = 'teacher'),
    'its ended role is kept';
end $$;

\ir ../../migrations/0025_gildo_teaches_with_email_login.sql

\echo '0025_gildo_teaches_with_email_login_test: OK'
