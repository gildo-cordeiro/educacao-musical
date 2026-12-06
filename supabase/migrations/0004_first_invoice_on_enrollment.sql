-- Billing never reaches back before the enrollment was registered in the app.
alter table enrollments add column created_at timestamptz not null default now();

create or replace function first_billing_month(p_start_date date, p_created_at timestamptz) returns date
language sql immutable as $$
  select date_trunc('month', greatest(p_start_date, p_created_at::date))::date;
$$;

-- The first invoice never falls due before the student starts.
create or replace function invoice_due_date(p_month date, p_due_day int, p_start_date date) returns date
language sql immutable as $$
  select greatest(
    least(p_month + (p_due_day - 1), (p_month + interval '1 month - 1 day')::date),
    p_start_date);
$$;

create or replace function generate_invoices(p_month date) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_month date := date_trunc('month', p_month)::date;
  v_count int;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode gerar mensalidades';
  end if;
  insert into invoices (enrollment_id, reference_month, due_date, amount)
  select e.id, v_month, invoice_due_date(v_month, e.due_day, e.start_date), e.monthly_fee
    from enrollments e
   where e.status = 'active' and v_month >= first_billing_month(e.start_date, e.created_at)
  on conflict (enrollment_id, reference_month) do nothing;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

-- Without a login (auth.uid() is null) the owner check above is skipped, so only logged-in users may call it.
revoke execute on function generate_invoices(date) from public, anon;
grant execute on function generate_invoices(date) to authenticated;

-- An active enrollment always has its first invoice right away instead of waiting for the month to be
-- opened. Back-dated enrollments (students already at the school) start in the current month and are
-- never overdue the moment they are saved.
create or replace function ensure_first_invoice(e enrollments) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_month date := greatest(first_billing_month(e.start_date, e.created_at), date_trunc('month', current_date)::date);
begin
  insert into invoices (enrollment_id, reference_month, due_date, amount)
  values (e.id, v_month,
          greatest(invoice_due_date(v_month, e.due_day, e.start_date), least(current_date, v_month + interval '1 month - 1 day')::date),
          e.monthly_fee)
  on conflict (enrollment_id, reference_month) do nothing;
end $$;

create or replace function create_first_invoice() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'active' then
    perform ensure_first_invoice(new);
  end if;
  return new;
end $$;

create trigger trg_create_first_invoice
after insert on enrollments
for each row execute function create_first_invoice();

-- Edits fix the open invoices from this month on; paid and past invoices keep their history.
create or replace function sync_open_invoices() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'ended' then
    delete from invoices
     where enrollment_id = new.id and status = 'open'
       and reference_month >= date_trunc('month', current_date);
    return new;
  end if;

  delete from invoices
   where enrollment_id = new.id and status = 'open'
     and reference_month < first_billing_month(new.start_date, new.created_at);

  update invoices
     set amount = new.monthly_fee,
         due_date = invoice_due_date(reference_month, new.due_day, new.start_date)
   where enrollment_id = new.id and status = 'open'
     and reference_month >= date_trunc('month', current_date);

  perform ensure_first_invoice(new);
  return new;
end $$;

create trigger trg_sync_open_invoices
after update of monthly_fee, due_day, start_date, status on enrollments
for each row execute function sync_open_invoices();
