-- The first month's invoice never falls due before the student starts.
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
   where e.status = 'active' and e.start_date < v_month + interval '1 month'
  on conflict (enrollment_id, reference_month) do nothing;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

-- generate_invoices runs when the owner opens a month, so an enrollment created later in that
-- month would wait until the screen is reopened; this gives it its invoice right away.
-- Back-dated enrollments (students already at the school when the app started) start billing
-- this month instead of getting one stray overdue invoice from the past.
create or replace function create_first_invoice() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_month date := greatest(date_trunc('month', new.start_date), date_trunc('month', current_date))::date;
begin
  if new.status = 'active' then
    insert into invoices (enrollment_id, reference_month, due_date, amount)
    values (new.id, v_month, invoice_due_date(v_month, new.due_day, new.start_date), new.monthly_fee)
    on conflict (enrollment_id, reference_month) do nothing;
  end if;
  return new;
end $$;

create trigger trg_create_first_invoice
after insert on enrollments
for each row execute function create_first_invoice();

-- Fixing an enrollment's fee or due day updates its open invoices from this month on;
-- paid and past invoices keep their history.
create or replace function sync_open_invoices() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update invoices
     set amount = new.monthly_fee,
         due_date = invoice_due_date(reference_month, new.due_day, new.start_date)
   where enrollment_id = new.id
     and status = 'open'
     and reference_month >= date_trunc('month', current_date);
  return new;
end $$;

create trigger trg_sync_open_invoices
after update of monthly_fee, due_day, start_date on enrollments
for each row execute function sync_open_invoices();
