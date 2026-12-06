\set ON_ERROR_STOP 1

insert into auth.users values ('00000000-0000-0000-0000-000000000001', 'owner@test', null);
insert into students (name) values ('Ana'), ('Bia'), ('Caio'), ('Duda');
insert into teachers (name, payout_percentage) values ('Prof', 50);

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

create function pg_temp.enroll(p_student text, p_fee numeric, p_start date, p_due_day int,
                               p_status enrollment_status default 'active') returns bigint
language sql as $$
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day, status)
  select s.id, 1, (select id from teachers limit 1), 1, p_fee, p_start, p_due_day, p_status
    from students s where s.name = p_student
  returning id;
$$;

do $$
declare
  v_month date := date_trunc('month', current_date)::date;
  v_ana bigint;
  v_bia bigint;
  v_caio bigint;
begin
  v_ana := pg_temp.enroll('Ana', 70, v_month, 31);
  assert (select due_date from invoices where enrollment_id = v_ana)
         = (v_month + interval '1 month - 1 day')::date, 'due day 31 falls on the last day of the month';

  v_bia := pg_temp.enroll('Bia', 60, v_month + 19, 10);
  assert (select due_date from invoices where enrollment_id = v_bia) = v_month + 19,
    'first invoice never falls due before the start date';

  v_caio := pg_temp.enroll('Caio', 60, '2025-03-01', 5);
  assert (select reference_month from invoices where enrollment_id = v_caio) = v_month,
    'back-dated enrollment starts billing this month';
  assert (select count(*) from invoices where enrollment_id = v_caio) = 1, 'no stray past invoices';

  perform pg_temp.enroll('Duda', 60, v_month, 10, 'ended');
  assert not exists (select 1 from invoices i join enrollments e on e.id = i.enrollment_id
                      where e.status = 'ended'), 'ended enrollments get no invoice';

  assert generate_invoices((v_month + interval '1 month')::date) = 3, 'next month for active enrollments only';
  assert generate_invoices((v_month + interval '1 month')::date) = 0, 'running twice creates no duplicates';
  assert generate_invoices('2020-01-01') = 0, 'no invoices before the start date';

  update enrollments set monthly_fee = 75 where id = v_ana;
  assert (select count(*) from invoices where enrollment_id = v_ana and amount = 75) = 2,
    'fixing the fee updates open invoices from this month on';

  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix'
   where enrollment_id = v_ana and reference_month = v_month;
  assert (select amount from payouts) = 37.50, 'payout is 50% of the invoice';

  update enrollments set monthly_fee = 80 where id = v_ana;
  assert (select amount from invoices where enrollment_id = v_ana and reference_month = v_month) = 75,
    'paid invoices keep their amount';

  update invoices set status = 'open', paid_on = null, payment_method = null
   where enrollment_id = v_ana and reference_month = v_month;
  assert (select count(*) from payouts) = 0, 'undoing a payment removes a pending payout';
end $$;

\echo 'invoices_test: OK'
