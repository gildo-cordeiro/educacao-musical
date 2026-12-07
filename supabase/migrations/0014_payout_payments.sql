-- No screen paid payouts before, but rows edited by hand must not stop the constraint below.
update payouts set paid_on = coalesce(paid_on, current_date) where status = 'paid';
update payouts set paid_on = null where status = 'pending';

alter table payouts
  add constraint payouts_paid_on_matches_status check ((status = 'paid') = (paid_on is not null));

create or replace function mark_payouts_paid(p_ids bigint[], p_paid_on date) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_count int;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode registrar repasses';
  end if;
  if p_paid_on is null then
    raise exception 'Informe a data do pagamento';
  end if;
  if p_paid_on > current_date then
    raise exception 'A data do pagamento não pode ser no futuro';
  end if;
  update payouts set status = 'paid', paid_on = p_paid_on
   where id = any(p_ids) and status = 'pending';
  get diagnostics v_count = row_count;
  return v_count;
end $$;

-- If the invoice was un-marked as paid meanwhile, the payout has nothing left to pay,
-- so it goes away like any pending payout of an unpaid invoice (see create_payout).
create or replace function undo_payout_payment(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode registrar repasses';
  end if;
  update payouts set status = 'pending', paid_on = null where id = p_id and status = 'paid';
  delete from payouts p
   using invoices i
   where p.id = p_id and i.id = p.invoice_id and p.status = 'pending' and i.status <> 'paid';
end $$;

revoke execute on function mark_payouts_paid(bigint[], date) from public, anon;
revoke execute on function undo_payout_payment(bigint) from public, anon;
grant execute on function mark_payouts_paid(bigint[], date) to authenticated;
grant execute on function undo_payout_payment(bigint) to authenticated;
