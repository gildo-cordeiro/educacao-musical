\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, payout_percentage, pix_key, profile_id) values
  ('Ana', 50, 'pix-ana', '00000000-0000-0000-0000-000000000002'),
  ('Rui', 60, 'pix-rui', null);

update schools set default_payout_percentage = 45;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from teacher_directory()) = 0, 'the teachers list stays closed without the switch';
  assert (select count(*) from teachers) = 1, 'a teacher reads only their own row';
  begin
    perform teacher_save(null, 'Novo', null, true, '{}');
    raise exception 'expected creating a teacher to need its switch';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
  begin
    perform teacher_remove(1);
    raise exception 'expected removing a teacher to need its switch';
  exception when raise_exception then
    assert sqlerrm like 'O administrador não liberou%', sqlerrm;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('teachers_manage', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_new bigint;
  v_rui bigint := (select id from teacher_directory() where name = 'Rui');
  v_instrument bigint := (select id from instruments limit 1);
begin
  assert (select count(*) from teachers) = 1, 'the switch does not open the teachers table';
  assert (select count(*) from teacher_directory()) = 2, 'with the switch a teacher lists the teachers of the school';
  v_new := teacher_save(null, 'Bia', '85988880000', true, array[v_instrument]);
  assert (select count(*) from teacher_directory_instruments() where teacher_id = v_new) = 1, 'the instruments are saved';
  perform teacher_save(v_new, 'Bia Souza', null, false, '{}');
  assert (select name from teacher_directory() where id = v_new) = 'Bia Souza', 'the name is edited';
  assert (select count(*) from teacher_directory_instruments() where teacher_id = v_new) = 0, 'the instruments are replaced';
  perform teacher_save(v_rui, 'Rui Lima', null, true, '{}');
  begin
    perform teacher_save(v_rui, 'Rui', null, true, array[-1]);
    raise exception 'expected an unknown instrument to be refused';
  exception when raise_exception then
    assert sqlerrm like 'Escolha só instrumentos%', sqlerrm;
  end;
  begin
    perform teacher_save(null, '  ', null, true, '{}');
    raise exception 'expected an empty name to be refused';
  exception when raise_exception then
    assert sqlerrm like 'Confira o nome%', sqlerrm;
  end;
  begin
    perform teacher_save(-5, 'Ninguém', null, true, '{}');
    raise exception 'expected an unknown teacher to be refused';
  exception when raise_exception then
    assert sqlerrm like 'Professor não encontrado%', sqlerrm;
  end;
  begin
    perform teacher_remove((select id from teacher_directory() where name = 'Ana'));
    raise exception 'expected a teacher not to remove themselves';
  exception when raise_exception then
    assert sqlerrm like 'Você não pode excluir o seu próprio%', sqlerrm;
  end;
  perform teacher_remove(teacher_save(null, 'Caio', null, true, '{}'));
  assert (select count(*) from teacher_directory()) = 3, 'a teacher removes another teacher';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert (select payout_percentage from teachers where name = 'Bia Souza') = 45, 'a new teacher gets the default payout of the school';
  assert not exists (select 1 from teachers where name = 'Caio'), 'the removed teacher is gone';
  assert (select payout_percentage from teachers where name = 'Rui Lima') = 60 and (select pix_key from teachers where name = 'Rui Lima') = 'pix-rui',
    'the payout and the Pix key of a teacher stay as the administrator set them';
  assert (select count(*) from teacher_directory()) = 0, 'an owner uses the table, not the teacher directory';
end $$;

\echo 'teacher_teachers_permissions_test: OK'
