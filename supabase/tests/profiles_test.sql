\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'gildo@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', '{"name": "Ana"}');

set role authenticated;

do $$
begin
  begin
    perform set_my_name('Ninguém');
    raise exception 'expected a call without a login to fail';
  exception when raise_exception then
    if sqlerrm <> 'Entre no app para mudar seu nome.' then raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  perform set_my_name('  Ana Souza ');
  assert (select name from profiles) = 'Ana Souza', 'a teacher renames themselves, trimmed';
  assert (select role from profiles) = 'teacher', 'the role is untouched';
  begin
    perform set_my_name('   ');
    raise exception 'expected a blank name to fail';
  exception when raise_exception then
    if sqlerrm <> 'Informe seu nome.' then raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert (select name from profiles where role = 'owner') = 'gildo', 'without a name, the e-mail prefix is used';
  perform set_my_name('Gildo');
  assert (select name from profiles where role = 'owner') = 'Gildo', 'the owner renames themselves';
  assert (select name from profiles where name = 'Ana Souza') is not null, 'nobody else is renamed';
end $$;
\echo 'profiles_test: OK'
