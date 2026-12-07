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
  perform pg_temp.expect_error(format('select record_payment(%s, current_date + 1, %L)', v_ana, 'pix'),
    'A data do pagamento não pode ser no futuro');
  perform pg_temp.expect_error(format('select record_payment(%s, null, %L)', v_ana, 'pix'),
    'Informe a data%');
  perform pg_temp.expect_error(format('select record_payment(%s, current_date, %L, 100)', v_ana, 'card'),
    '%invoices_card_fee_valid%');
  perform pg_temp.expect_error(format('select record_payment(%s, current_date, %L, -1)', v_ana, 'card'),
    '%invoices_card_fee_valid%');

  perform record_payment(v_ana, current_date - 2, 'card', 3.5);
  assert (select (status, paid_on, payment_method, card_fee) = ('paid', current_date - 2, 'card', 3.5)
            from invoices where id = v_ana), 'payment details are saved';
  assert (select amount from payouts where invoice_id = v_ana) = 50,
    'paying creates the payout, on the full amount';
  perform pg_temp.expect_error(format('select record_payment(%s, current_date, %L)', v_ana, 'pix'),
    'Essa mensalidade já está paga');

  perform record_payment(v_bia, current_date, 'cash', 5);
  assert (select card_fee from invoices where id = v_bia) = 0, 'only card payments keep a fee';

  assert undo_payment(v_ana) = false, 'undo reports no payout kept';
  assert (select (status, paid_on, payment_method, card_fee) is not distinct from ('open'::invoice_status, null::date, null::payment_method, 0::numeric)
            from invoices where id = v_ana), 'undo clears the payment details';
  assert not exists (select 1 from payouts where invoice_id = v_ana), 'undo removes the pending payout';
  perform pg_temp.expect_error(format('select undo_payment(%s)', v_ana), 'Essa mensalidade não está paga');

  update payouts set status = 'paid', paid_on = current_date where invoice_id = v_bia;
  assert undo_payment(v_bia) = true, 'undo reports the payout already paid to the teacher';
  assert exists (select 1 from payouts where invoice_id = v_bia), 'a payout already paid is kept';
  perform record_payment(v_bia, current_date, 'pix');
  assert (select count(*) from payouts where invoice_id = v_bia) = 1, 'paying again keeps one payout';
end $$;

reset role;
do $$
begin
  assert not has_function_privilege('anon', 'record_payment(bigint, date, payment_method, numeric)', 'execute'),
    'anonymous callers cannot record payments';
  assert not has_function_privilege('anon', 'undo_payment(bigint)', 'execute'),
    'anonymous callers cannot undo payments';
end $$;

insert into auth.users values ('00000000-0000-0000-0000-000000000002', 'prof@test', null);
update teachers set profile_id = '00000000-0000-0000-0000-000000000002';

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$
begin
  perform pg_temp.expect_error('select record_payment(1, current_date, ''pix'')', 'Só o dono%');
  perform pg_temp.expect_error('select undo_payment(1)', 'Só o dono%');
end $$;
reset role;

\echo 'payments_test: OK'
