\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, payout_percentage, profile_id) values ('Ana', 50, '00000000-0000-0000-0000-000000000002');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare v_rows int;
begin
  assert (select count(*) from instruments) >= 1 and (select count(*) from rooms) >= 1 and (select count(*) from plans) >= 1,
    'a teacher reads the catalog';
  begin
    insert into rooms (name) values ('Sala nova');
    raise exception 'expected a teacher not to create rooms';
  exception when insufficient_privilege then null;
  end;
  update instruments set name = 'Trocado';
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher edits no instrument';
  update plans set standard_price = 1;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher edits no plan';
  delete from rooms;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher deletes no room';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('catalog_manage', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare v_rows int;
begin
  begin
    insert into rooms (name) values ('Sala depois');
    raise exception 'expected an old catalog switch not to open the catalog';
  exception when insufficient_privilege then null;
  end;
  update instruments set name = 'Trocado';
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'an old catalog switch does not let a teacher edit instruments';
  delete from plans;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'an old catalog switch does not let a teacher delete plans';
end $$;

\echo 'teacher_catalog_permissions_test: OK'
