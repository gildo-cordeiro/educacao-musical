\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into students (name) values ('Bia'), ('Caio');
insert into teachers (name, payout_percentage, pix_key) values ('Ana', 50, 'pix-ana');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

create function pg_temp.paid_invoice(p_student text) returns bigint
language plpgsql as $$
declare v_invoice bigint;
begin
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
  select s.id, 1, (select id from teachers limit 1), 1, 100, '2025-03-01', 10
    from students s where s.name = p_student;
  select i.id into v_invoice from invoices i join enrollments e on e.id = i.enrollment_id
    join students s on s.id = e.student_id where s.name = p_student;
  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where id = v_invoice;
  return v_invoice;
end $$;

do $$
declare
  v_bia_invoice bigint := pg_temp.paid_invoice('Bia');
  v_caio_invoice bigint := pg_temp.paid_invoice('Caio');
  v_bia bigint := (select id from payouts where invoice_id = v_bia_invoice);
  v_caio bigint := (select id from payouts where invoice_id = v_caio_invoice);
begin
  begin
    perform mark_payouts_paid(array[v_bia], current_date + 1);
    raise exception 'expected a future date to fail';
  exception when raise_exception then
    if sqlerrm not like '%futuro%' then raise; end if;
  end;
  begin
    perform mark_payouts_paid(array[v_bia], null);
    raise exception 'expected a missing date to fail';
  exception when raise_exception then
    if sqlerrm not like 'Informe a data%' then raise; end if;
  end;

  begin
    update payouts set status = 'paid' where id = v_bia;
    raise exception 'expected paid without a date to fail';
  exception when check_violation then null;
  end;

  assert mark_payouts_paid(array[v_bia, v_caio], current_date - 2) = 2, 'marks all given payouts';
  assert (select paid_on from payouts where id = v_bia) = current_date - 2, 'keeps the payment date';
  assert mark_payouts_paid(array[v_bia], current_date) = 0, 'already paid payouts are left alone';
  assert (select paid_on from payouts where id = v_bia) = current_date - 2, 'and keep their first date';

  perform undo_payout_payment(v_bia);
  assert (select status from payouts where id = v_bia) = 'pending', 'undo puts the payout back to pending';
  assert (select paid_on from payouts where id = v_bia) is null, 'and clears the date';

  update invoices set status = 'open', paid_on = null, payment_method = null where id = v_caio_invoice;
  assert exists (select 1 from payouts where id = v_caio), 'a paid payout survives un-marking its invoice';
  perform undo_payout_payment(v_caio);
  assert not exists (select 1 from payouts where id = v_caio), 'undo removes it once the invoice is unpaid';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from payouts) = 0, 'a teacher sees no payouts';
  begin
    perform mark_payouts_paid(array(select id from payouts), current_date);
    raise exception 'expected teacher to be blocked';
  exception when raise_exception then
    if sqlerrm not like 'Só o dono%' then raise; end if;
  end;
  begin
    perform undo_payout_payment(1);
    raise exception 'expected teacher to be blocked';
  exception when raise_exception then
    if sqlerrm not like 'Só o dono%' then raise; end if;
  end;
end $$;

\echo 'payouts_test: OK'
