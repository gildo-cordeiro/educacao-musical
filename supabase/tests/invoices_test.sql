\set ON_ERROR_STOP 1

insert into auth.users values ('00000000-0000-0000-0000-000000000001', 'owner@test', null);
insert into students (name) values ('Ana'), ('Bia');
insert into teachers (name, payout_percentage) values ('Prof', 50);

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v_ana bigint := (select id from students where name = 'Ana');
  v_bia bigint := (select id from students where name = 'Bia');
  v_teacher bigint := (select id from teachers limit 1);
  v_enrollment bigint;
begin
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
  values (v_ana, 1, v_teacher, 1, 70, '2027-01-31', 31) returning id into v_enrollment;
  assert (select due_date from invoices where enrollment_id = v_enrollment) = '2027-01-31',
    'first invoice on enrollment';

  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, status)
  values (v_bia, 1, v_teacher, 1, 60, '2027-01-10', 10, 'ended');

  assert generate_invoices('2027-02-01') = 1, 'only the active enrollment gets February';
  assert generate_invoices('2027-02-01') = 0, 'running twice creates no duplicates';
  assert (select due_date from invoices where reference_month = '2027-02-01') = '2027-02-28',
    'due day 31 falls on the last day of February';
  assert generate_invoices('2026-12-01') = 0, 'no invoices before the start date';

  update invoices set status = 'paid', paid_on = '2027-02-27', payment_method = 'pix'
   where reference_month = '2027-02-01';
  assert (select amount from payouts) = 35, 'payout is 50% of the invoice';

  update invoices set status = 'open', paid_on = null, payment_method = null
   where reference_month = '2027-02-01';
  assert (select count(*) from payouts) = 0, 'undoing a payment removes a pending payout';
end $$;

\echo 'invoices_test: OK'
