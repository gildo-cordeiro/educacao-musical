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
    raise exception 'expected a teacher not to create rooms by default';
  exception when insufficient_privilege then null;
  end;
  update instruments set name = 'Trocado';
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher edits no instrument by default';
  update plans set standard_price = 1;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher edits no plan by default';
  delete from rooms;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher deletes no room by default';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('catalog_manage', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare v_instrument bigint; v_plan bigint;
begin
  insert into rooms (name) values ('Sala da professora');
  assert (select school_id from rooms where name = 'Sala da professora') = current_school_id(), 'the room belongs to the school of the teacher';
  update rooms set name = 'Sala renomeada' where name = 'Sala da professora';
  assert exists (select 1 from rooms where name = 'Sala renomeada'), 'with the switch a teacher edits a room';
  delete from rooms where name = 'Sala renomeada';
  assert not exists (select 1 from rooms where name = 'Sala renomeada'), 'with the switch a teacher deletes a room';
  insert into instruments (name) values ('Violino') returning id into v_instrument;
  update instruments set name = 'Violino 2' where id = v_instrument;
  delete from instruments where id = v_instrument;
  insert into plans (name, classes_per_week, drums_price, standard_price) values ('Plano 7x', 7, 100, 90) returning id into v_plan;
  update plans set standard_price = 95 where id = v_plan;
  assert (select standard_price from plans where id = v_plan) = 95, 'with the switch a teacher edits a plan';
  delete from plans where id = v_plan;
  assert not exists (select 1 from plans where id = v_plan), 'with the switch a teacher deletes a plan';
  begin
    update rooms set school_id = school_id + 1000;
    raise exception 'expected the school of a room to stay';
  exception when others then
    assert sqlerrm not like 'expected%', sqlerrm;
  end;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update teacher_permissions set enabled = false where permission = 'catalog_manage';
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  begin
    insert into rooms (name) values ('Sala depois');
    raise exception 'expected the switch off to close the catalog again';
  exception when insufficient_privilege then null;
  end;
end $$;

\echo 'teacher_catalog_permissions_test: OK'
