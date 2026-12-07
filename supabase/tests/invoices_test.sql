\set ON_ERROR_STOP 1

insert into auth.users values ('00000000-0000-0000-0000-000000000001', 'owner@test', null);
insert into students (name) values ('Ana'), ('Bia'), ('Caio'), ('Duda'), ('Eva');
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
  v_next date := (date_trunc('month', current_date) + interval '1 month')::date;
  v_ana bigint;
  v_bia bigint;
  v_caio bigint;
  v_duda bigint;
  v_eva bigint;
begin
  v_ana := pg_temp.enroll('Ana', 70, v_next, 31);
  assert (select due_date from invoices where enrollment_id = v_ana)
         = (v_next + interval '1 month - 1 day')::date, 'due day 31 falls on the last day of the month';

  v_bia := pg_temp.enroll('Bia', 60, v_next + 19, 10);
  assert (select due_date from invoices where enrollment_id = v_bia) = v_next + 19,
    'first invoice never falls due before the start date';

  v_caio := pg_temp.enroll('Caio', 60, '2025-03-01', 1);
  assert (select reference_month from invoices where enrollment_id = v_caio) = v_month,
    'back-dated enrollment starts billing this month';
  assert (select due_date from invoices where enrollment_id = v_caio) >= current_date,
    'back-dated enrollment is not overdue when saved';
  assert generate_invoices((v_month - interval '1 month')::date) = 0,
    'no invoices before the enrollment was registered';

  v_duda := pg_temp.enroll('Duda', 60, v_month, 10, 'ended');
  assert not exists (select 1 from invoices where enrollment_id = v_duda), 'ended enrollments get no invoice';

  assert generate_invoices(v_next) = 1, 'next month for active enrollments already billing';
  assert generate_invoices(v_next) = 0, 'running twice creates no duplicates';

  update enrollments set monthly_fee = 75 where id = v_ana;
  assert (select amount from invoices where enrollment_id = v_ana) = 75, 'fixing the fee updates open invoices';

  update enrollments set due_day = 15 where id = v_ana;
  assert (select due_date from invoices where enrollment_id = v_ana) = v_next + 14, 'fixing the due day too';

  v_eva := pg_temp.enroll('Eva', 60, v_next + 2, 3);
  update enrollments set start_date = v_next + interval '1 month' + interval '9 days' where id = v_eva;
  assert (select reference_month from invoices where enrollment_id = v_eva) = (v_next + interval '1 month')::date,
    'moving the start to a later month moves the first invoice';
  assert (select count(*) from invoices where enrollment_id = v_eva) = 1, 'no invoice left in the old month';

  update enrollments set status = 'ended' where id = v_eva;
  assert not exists (select 1 from invoices where enrollment_id = v_eva), 'ending removes open future invoices';
  update enrollments set status = 'active' where id = v_eva;
  assert exists (select 1 from invoices where enrollment_id = v_eva), 'reactivating creates the invoice again';

  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where enrollment_id = v_ana;
  assert (select amount from payouts) = 37.50, 'payout is 50% of the invoice';

  update enrollments set monthly_fee = 80 where id = v_ana;
  assert (select amount from invoices where enrollment_id = v_ana) = 75, 'paid invoices keep their amount';

  update invoices set status = 'open', paid_on = null, payment_method = null where enrollment_id = v_ana;
  assert (select count(*) from payouts) = 0, 'undoing a payment removes a pending payout';
end $$;

reset role;
do $$
begin
  assert not has_function_privilege('anon', 'generate_invoices(date)', 'execute'),
    'anonymous callers cannot generate invoices';
end $$;

-- Finances are owner-only: a teacher sees no invoices, not even their own students'.
insert into auth.users values ('00000000-0000-0000-0000-000000000002', 'prof@test', null);
update teachers set profile_id = '00000000-0000-0000-0000-000000000002';

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$
begin
  assert not exists (select 1 from invoices_with_status), 'teachers never see invoices';
  begin
    perform generate_invoices(current_date);
    raise exception 'expected teacher to be blocked';
  exception when raise_exception then
    if sqlerrm not like 'Só o dono%' then raise; end if;
  end;
end $$;
reset role;

\echo 'invoices_test: OK'
