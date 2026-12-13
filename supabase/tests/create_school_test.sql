\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'novo@test', '{"name": "Nina"}'),
  ('00000000-0000-0000-0000-000000000002', 'outro@test', null);

create function pg_temp.error_of(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlerrm;
end $$;

do $$
begin
  assert (select name from profiles where id = '00000000-0000-0000-0000-000000000001') = 'Nina', 'the name comes from the sign-up';
  assert not exists (select 1 from user_roles where user_id in
    ('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002')),
    'a new login belongs to no school and is not the owner';
  assert not exists (select 1 from profiles where role = 'owner'), 'the first login does not become the owner';
end $$;

create function pg_temp.create_school(p_user uuid, p_name text, p_cnpj text) returns bigint language plpgsql as $$
declare
  v_school bigint;
begin
  insert into schools (name, cnpj) values (p_name, p_cnpj) returning id into v_school;
  insert into user_roles (school_id, user_id, role) values (v_school, p_user, 'owner');
  return v_school;
end $$;

create temp table made as
  select pg_temp.create_school('00000000-0000-0000-0000-000000000001', 'Escola Nova', '11222333000181') as id;
select pg_temp.create_school('00000000-0000-0000-0000-000000000002', 'Segunda', '11444777000161');

do $$
begin
  assert pg_temp.error_of('select pg_temp.create_school(''00000000-0000-0000-0000-000000000001'', ''Outra'', ''27865757000102'')')
    like '%já pertence a outra escola%', 'one school per login, by the trigger';
  assert pg_temp.error_of('insert into schools (name, cnpj) values (''Repetida'', ''11222333000181'')')
    like '%schools_cnpj_unique%', 'two schools do not share a CNPJ';
end $$;

grant select on made to authenticated;
set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v bigint := (select id from made);
begin
  assert current_school_id() = v, 'the creator sees the new school';
  assert (select count(*) from schools) = 1 and (select name from schools) = 'Escola Nova', 'the creator sees only their own school';
  assert (select count(*) from user_roles) = 1, 'the creator sees only their own roles';
  assert pg_temp.error_of('insert into schools (name) values (''Direta'')') is not null, 'a login cannot create a school directly';
  assert pg_temp.error_of('insert into user_roles (school_id, user_id, role) values (' || v || ', ''00000000-0000-0000-0000-000000000002'', ''teacher'')')
    is not null, 'a login cannot write roles directly';
end $$;
