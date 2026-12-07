-- Manual payment entry (issue #11). The payout trigger from 0001 reacts to the status change.

alter table invoices
  add constraint invoices_paid_details
    check (status = 'open' or (paid_on is not null and payment_method is not null)),
  add constraint invoices_card_fee_valid
    check (card_fee >= 0 and card_fee < amount and (card_fee = 0 or payment_method = 'card'));

create or replace function record_payment(p_invoice bigint, p_paid_on date, p_method payment_method,
                                          p_card_fee numeric default 0) returns void
language plpgsql security invoker set search_path = public as $$
begin
  if not is_owner() then
    raise exception 'Só o dono pode dar baixa em mensalidades';
  end if;
  if p_paid_on is null or p_method is null then
    raise exception 'Informe a data e a forma de pagamento';
  end if;
  if p_paid_on > current_date then
    raise exception 'A data do pagamento não pode ser no futuro';
  end if;
  update invoices
     set status = 'paid', paid_on = p_paid_on, payment_method = p_method,
         card_fee = case when p_method = 'card' then coalesce(p_card_fee, 0) else 0 end
   where id = p_invoice and status = 'open';
  if not found then
    raise exception 'Essa mensalidade já está paga';
  end if;
end $$;

-- Returns true when the teacher was already paid, so the payout stays as a record of that payment.
create or replace function undo_payment(p_invoice bigint) returns boolean
language plpgsql security invoker set search_path = public as $$
begin
  if not is_owner() then
    raise exception 'Só o dono pode desfazer pagamentos';
  end if;
  update invoices
     set status = 'open', paid_on = null, payment_method = null, card_fee = 0
   where id = p_invoice and status = 'paid';
  if not found then
    raise exception 'Essa mensalidade não está paga';
  end if;
  return exists (select 1 from payouts where invoice_id = p_invoice);
end $$;

revoke execute on function record_payment(bigint, date, payment_method, numeric) from public, anon;
revoke execute on function undo_payment(bigint) from public, anon;
grant execute on function record_payment(bigint, date, payment_method, numeric) to authenticated;
grant execute on function undo_payment(bigint) to authenticated;
