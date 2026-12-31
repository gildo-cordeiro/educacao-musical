\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into students (name) values ('Bia'), ('Caio');
insert into teachers (name, payout_percentage, profile_id) values
  ('Ana', 50, '00000000-0000-0000-0000-000000000002'),
  ('Rui', 50, '00000000-0000-0000-0000-000000000003');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

create function pg_temp.paid_invoice(p_student text, p_teacher text, p_fee numeric) returns bigint
language plpgsql as $$
declare v_invoice bigint;
begin
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
  select s.id, 1, (select id from teachers where name = p_teacher), 1, p_fee, date_trunc('month', current_date)::date, 10
    from students s where s.name = p_student;
  select i.id into v_invoice from invoices i join enrollments e on e.id = i.enrollment_id
    join students s on s.id = e.student_id where s.name = p_student;
  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where id = v_invoice;
  return v_invoice;
end $$;

select pg_temp.paid_invoice('Bia', 'Ana', 200), pg_temp.paid_invoice('Caio', 'Rui', 300);

do $$
begin
  insert into teacher_permissions (permission, enabled) values ('payouts_per_student', true);
  assert (select school_id from teacher_permissions) = current_school_id(), 'the school comes from the login';
  assert teacher_allowed('payouts_per_student', false), 'the owner row is read back';
  delete from teacher_permissions;
  assert not teacher_allowed('payouts_per_student', false) and teacher_allowed('own_payouts', true), 'defaults apply with no row';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_groups int;
begin
  assert (select count(*) from my_payout_groups(current_date)) = 1, 'Ana sees one group of her own';
  assert (select total from my_payout_groups(current_date)) = 100, 'only her own payout counts (50% of 200)';
  assert (select payouts from my_payout_groups(current_date)) = 1;
  assert (select count(*) from my_payout_details(current_date)) = 0, 'no per-student rows by default';
  assert (select count(*) from payouts) = 0, 'the payouts table stays closed to a teacher';

  begin
    insert into teacher_permissions (permission, enabled) values ('payouts_per_student', true);
    raise exception 'expected a teacher not to write permissions';
  exception when insufficient_privilege then null;
  end;
  assert (select count(*) from teacher_permissions) = 0, 'a teacher reads the school''s permission rows';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('payouts_per_student', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from my_payout_details(current_date)) = 1, 'per-student rows once released';
  assert (select student_name from my_payout_details(current_date)) = 'Bia' and (select amount from my_payout_details(current_date)) = 100;
  assert (select count(*) from teacher_permissions) = 1, 'a teacher can read the flag';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update teacher_permissions set enabled = false where permission = 'payouts_per_student';
insert into teacher_permissions (permission, enabled) values ('own_payouts', false);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from my_payout_groups(current_date)) = 0 and (select count(*) from my_payout_details(current_date)) = 0,
    'nothing when own_payouts is off';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert (select count(*) from my_payout_groups(current_date)) = 0, 'an owner has no payouts of their own';
end $$;

\echo 'teacher_permissions_test: OK'
