\set ON_ERROR_STOP 1

insert into auth.users values ('00000000-0000-0000-0000-000000000001', 'owner@test', null);
insert into students (name) values ('Ana'), ('Bia');
insert into teachers (name, payout_percentage) values ('Prof', 50);

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

create function pg_temp.expect_error(p_sql text, p_message text) returns void
language plpgsql as $$
begin
  execute p_sql;
  raise exception 'expected error: %', p_message using errcode = 'XX000';
exception
  when sqlstate 'XX000' then raise;
  when others then
    if sqlerrm not like p_message then
      raise exception 'expected "%", got "%"', p_message, sqlerrm;
    end if;
end $$;

insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
select s.id, 1, (select id from teachers limit 1), 1, 100, current_date, 10
  from students s;

do $$
declare
  v_ana bigint := (select i.id from invoices i join enrollments e on e.id = i.enrollment_id
                    join students s on s.id = e.student_id where s.name = 'Ana');
  v_bia bigint := (select i.id from invoices i join enrollments e on e.id = i.enrollment_id
                    join students s on s.id = e.student_id where s.name = 'Bia');
begin
  perform pg_temp.expect_error(format('update invoices set status = %L where id = %s', 'paid', v_ana),
    '%invoices_paid_details%');
  perform pg_temp.expect_error(
    format('update invoices set status = %L, paid_on = current_date, payment_method = %L, card_fee = 100 where id = %s', 'paid', 'card', v_ana),
    '%invoices_card_fee_valid%');
  perform pg_temp.expect_error(
    format('update invoices set status = %L, paid_on = current_date, payment_method = %L, card_fee = -1 where id = %s', 'paid', 'card', v_ana),
    '%invoices_card_fee_valid%');
  perform pg_temp.expect_error(
    format('update invoices set status = %L, paid_on = current_date, payment_method = %L, card_fee = 3 where id = %s', 'paid', 'pix', v_ana),
    '%invoices_card_fee_valid%');

  update invoices set status = 'paid', paid_on = current_date - 2, payment_method = 'card', card_fee = 3.5 where id = v_ana;
  assert (select amount from payouts where invoice_id = v_ana) = 50,
    'paying creates the payout, on the full amount';

  update invoices set status = 'paid', paid_on = current_date, payment_method = 'cash' where id = v_bia;
  update invoices set status = 'open', paid_on = null, payment_method = null, card_fee = 0 where id = v_ana;
  assert not exists (select 1 from payouts where invoice_id = v_ana), 'reopening removes the pending payout';

  update payouts set status = 'paid', paid_on = current_date where invoice_id = v_bia;
  update invoices set status = 'open', paid_on = null, payment_method = null where id = v_bia;
  assert exists (select 1 from payouts where invoice_id = v_bia), 'a payout already paid is kept';
  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where id = v_bia;
  assert (select count(*) from payouts where invoice_id = v_bia) = 1, 'paying again keeps one payout';
end $$;

reset role;
insert into auth.users values ('00000000-0000-0000-0000-000000000002', 'prof@test', null);
update teachers set profile_id = '00000000-0000-0000-0000-000000000002';

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$
declare
  v_count int;
begin
  update invoices set status = 'open', paid_on = null, payment_method = null;
  get diagnostics v_count = row_count;
  assert v_count = 0, 'a teacher cannot change invoices';
end $$;
reset role;

\echo 'payments_test: OK'
