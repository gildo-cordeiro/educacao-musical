-- generate_invoices runs when the owner opens a month, so an enrollment created later in that
-- month would wait until the screen is reopened; this gives it its first invoice right away.
create or replace function create_first_invoice() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_month date := date_trunc('month', new.start_date)::date;
begin
  if new.status = 'active' then
    insert into invoices (enrollment_id, reference_month, due_date, amount)
    values (new.id, v_month,
            least(v_month + (new.due_day - 1), (v_month + interval '1 month - 1 day')::date),
            new.monthly_fee)
    on conflict (enrollment_id, reference_month) do nothing;
  end if;
  return new;
end $$;

create trigger trg_create_first_invoice
after insert on enrollments
for each row execute function create_first_invoice();
