\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'gildo@test', null),
  ('00000000-0000-0000-0000-000000000002', '558491662858@tel.invalid', null),
  ('00000000-0000-0000-0000-000000000003', '5584988887777@tel.invalid', null);

do $$
begin
  assert (select role from profiles where id = '00000000-0000-0000-0000-000000000002') = 'teacher',
    'before the migration, the dashboard login is a teacher';
end $$;

-- Migration 0020 ran before these logins existed; run it again as it runs on the real database.
\ir ../migrations/0020_school_owner_login.sql

do $$
begin
  assert (select role from profiles where id = '00000000-0000-0000-0000-000000000001') = 'owner', 'Gildo stays an owner';
  assert (select role from profiles where id = '00000000-0000-0000-0000-000000000002') = 'owner', 'the school owner becomes one';
  assert (select role from profiles where id = '00000000-0000-0000-0000-000000000003') = 'teacher', 'other logins are untouched';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert is_owner(), 'the school owner gets owner access';
end $$;
