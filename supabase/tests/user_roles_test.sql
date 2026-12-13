\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'admin@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'outro-admin@test', null);

create function pg_temp.error_of(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlerrm;
end $$;

do $$
declare
  v_school bigint := (select id from schools);
  v_admin uuid := '00000000-0000-0000-0000-000000000001';
  v_other uuid := '00000000-0000-0000-0000-000000000003';
  v_teacher bigint;
begin
  assert pg_temp.error_of(format('update user_roles set left_at = now() where user_id = %L', v_admin))
    = 'A escola precisa de pelo menos um administrador.', 'the last administrator cannot leave';
  assert pg_temp.error_of(format('update profiles set role = ''teacher'' where id = %L', v_admin))
    = 'A escola precisa de pelo menos um administrador.', 'nor stop being one';
  assert pg_temp.error_of(format('delete from user_roles where user_id = %L', v_admin))
    = 'A escola precisa de pelo menos um administrador.', 'nor be deleted';

  v_teacher := save_teacher(null, 'Gildo', null, null, 50, true, null, 'admin@test');
  assert (select array_agg(role::text order by role) from user_roles where user_id = v_admin and left_at is null)
    = '{owner,teacher}', 'an administrator who teaches has both roles';
  assert (select role from profiles where id = v_admin) = 'owner', 'and stays an administrator';
  assert pg_temp.error_of(format('insert into user_roles (school_id, user_id, role) values (%s, %L, ''teacher'')', v_school, v_admin))
    like '%user_roles_pkey%', 'the same role cannot be given twice';

  update profiles set role = 'owner' where id = v_other;
  assert (select array_agg(role::text) from user_roles where user_id = v_other and left_at is null) = '{owner}',
    'a second administrator';
  update user_roles set left_at = now() where user_id = v_admin and role = 'owner';
  assert exists (select 1 from user_roles where user_id = v_admin and role = 'teacher' and left_at is null),
    'with two administrators one can leave, keeping their other roles';

  update profiles set role = 'owner' where id = '00000000-0000-0000-0000-000000000002';
  update profiles set role = 'teacher' where id = '00000000-0000-0000-0000-000000000002';
  assert (select array_agg(role::text) from user_roles
           where user_id = '00000000-0000-0000-0000-000000000002' and left_at is null) = '{teacher}',
    'a role that ended is given back, and the administrator role ends again';
  assert (select count(*) from user_roles where user_id = '00000000-0000-0000-0000-000000000002') = 2,
    'ended roles are kept';

  update user_roles set left_at = now() where user_id = v_admin and role = 'teacher';
  perform link_teacher_login(v_teacher, 'admin@test');
  assert exists (select 1 from user_roles where user_id = v_admin and role = 'teacher' and left_at is null),
    'linking a login to a teacher again gives the teacher role back';

  update user_roles set left_at = now() where user_id = '00000000-0000-0000-0000-000000000002';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert current_school_id() is null, 'a login whose roles all ended has no school';
  assert (select count(*) from schools) = 0, 'and no longer reads it';
  assert pg_temp.error_of('insert into rooms (name) values (''Sala 9'')') = 'Seu login não está ligado a uma escola.',
    'and cannot save';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert current_school_id() = (select min(school_id) from user_roles), 'a login with an active role is in its school';
end $$;

reset role;

insert into auth.users values ('00000000-0000-0000-0000-000000000004', 'escola-b@test', null);

do $$
declare
  v_b bigint;
begin
  insert into schools (name) values ('Escola B') returning id into v_b;
  delete from user_roles where user_id = '00000000-0000-0000-0000-000000000004';
  insert into user_roles (school_id, user_id, role) values (v_b, '00000000-0000-0000-0000-000000000004', 'owner');
  delete from schools where id = v_b;
  assert not exists (select 1 from user_roles where school_id = v_b), 'deleting a school takes its roles with it';
end $$;

\echo 'user_roles_test: OK'
