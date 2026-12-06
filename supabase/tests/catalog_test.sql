\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, profile_id) values ('Ana', '00000000-0000-0000-0000-000000000002');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v_drums bigint := (select id from instruments where name = 'Bateria');
  v_start bigint := (select id from plans where name = 'Start');
  v_enrollment bigint;
begin
  insert into rooms (name) values ('Sala 5');
  update rooms set name = 'Estúdio' where name = 'Sala 5';
  insert into instruments (name, price_tier) values ('Canto', 'standard');
  update instruments set name = 'Teclado e piano' where name = 'Teclado';

  begin
    insert into rooms (name) values (' sala 1 ');
    raise exception 'expected duplicate room name to fail';
  exception when unique_violation then null;
  end;
  begin
    insert into instruments (name) values ('   ');
    raise exception 'expected blank instrument name to fail';
  exception when check_violation then null;
  end;
  begin
    update plans set drums_price = 0 where id = v_start;
    raise exception 'expected zero price to fail';
  exception when check_violation then null;
  end;

  insert into students (name) values ('Bia');
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day)
  values ((select id from students), v_drums, (select id from teachers), v_start, 70, 10)
  returning id into v_enrollment;
  perform generate_invoices(current_date);

  update plans set drums_price = 90, standard_price = 75 where id = v_start;
  assert (select monthly_fee from enrollments where id = v_enrollment) = 70,
    'a new plan price must not change an existing enrollment';
  assert (select amount from invoices where enrollment_id = v_enrollment) = 70,
    'a new plan price must not change an existing invoice';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare v_rows int;
begin
  assert (select count(*) from plans) = 3, 'a teacher can read plans';
  update plans set drums_price = 1;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher cannot change plan prices';
  update rooms set name = 'X';
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher cannot rename rooms';
  begin
    insert into instruments (name) values ('Flauta');
    raise exception 'expected teacher insert to fail';
  exception when insufficient_privilege then null;
  end;
end $$;

\echo 'catalog_test: OK'
