create table teacher_permissions (
  school_id  bigint not null references schools(id),
  permission text not null,
  enabled    boolean not null,
  updated_at timestamptz not null default now(),
  primary key (school_id, permission)
);

create trigger set_school_id before insert or update of school_id on teacher_permissions
  for each row execute function set_school_id();

alter table teacher_permissions enable row level security;

create policy owner_all on teacher_permissions for all to authenticated
  using ((select is_owner()) and school_id = (select current_school_id()))
  with check ((select is_owner()) and school_id = (select current_school_id()));
create policy teacher_read on teacher_permissions for select to authenticated
  using (school_id = (select current_school_id()));

revoke all on teacher_permissions from anon;

create or replace function teacher_allowed(p_permission text, p_default boolean) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select enabled from teacher_permissions where school_id = current_school_id() and permission = p_permission),
    p_default);
$$;

revoke execute on function teacher_allowed(text, boolean) from public, anon;
grant execute on function teacher_allowed(text, boolean) to authenticated;

create or replace function my_payout_groups(p_month date) returns table (status text, paid_on date, payouts bigint, total numeric)
language sql stable security definer set search_path = public as $$
  select p.status::text, p.paid_on, count(*), sum(p.amount)
    from payouts p join invoices i on i.id = p.invoice_id
   where p.teacher_id = my_teacher_id()
     and teacher_allowed('own_payouts', true)
     and i.reference_month = date_trunc('month', p_month)::date
   group by p.status, p.paid_on
   order by p.paid_on nulls last;
$$;

create or replace function my_payout_details(p_month date)
returns table (id bigint, amount numeric, status text, paid_on date, student_name text, instrument_name text)
language sql stable security definer set search_path = public as $$
  select p.id, p.amount, p.status::text, p.paid_on, s.name, ins.name
    from payouts p
    join invoices i on i.id = p.invoice_id
    join enrollments e on e.id = i.enrollment_id
    join students s on s.id = e.student_id
    join instruments ins on ins.id = e.instrument_id
   where p.teacher_id = my_teacher_id()
     and teacher_allowed('own_payouts', true)
     and teacher_allowed('payouts_per_student', false)
     and i.reference_month = date_trunc('month', p_month)::date
   order by s.name;
$$;

revoke execute on function my_payout_groups(date), my_payout_details(date) from public, anon;
grant execute on function my_payout_groups(date), my_payout_details(date) to authenticated;
