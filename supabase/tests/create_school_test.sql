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

set role anon;
do $$ begin
  assert pg_temp.error_of('select create_school(''X'', ''11222333000181'')') like '%permission denied%', 'without a login nobody creates a school';
end $$;
reset role;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

create temp table made as select create_school('  Escola Nova  ', '11222333000181') as id;

do $$
declare
  v bigint := (select id from made);
begin
  assert (select name from schools where id = v) = 'Escola Nova', 'the school is created with a trimmed name';
  assert (select tax_id from schools where id = v) = '11222333000181', 'the CNPJ is kept';
  assert (select array_agg(role::text) from user_roles where school_id = v) = array['owner'], 'the creator is the administrator';
  assert current_school_id() = v, 'the creator sees the new school';
  assert (select count(*) from schools) = 1, 'the creator sees only their own school';
  assert pg_temp.error_of('select create_school(''Outra'', ''11444777000161'')') like '%já pertence a uma escola%', 'one school per login';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$ begin
  assert pg_temp.error_of('select create_school(''Repetida'', ''11222333000181'')') like '%Já existe uma escola com este CNPJ%',
    'two schools do not share a CNPJ';
end $$;
select create_school('Segunda', '11444777000161');

do $$
begin
  assert (select count(*) from schools) = 1 and (select name from schools) = 'Segunda', 'schools do not see each other';
  assert (select count(*) from user_roles) = 1, 'a school does not see the other roles';
end $$;
