create or replace function teacher_invoices(p_month date, p_student bigint)
returns table (id bigint, reference_month date, due_date date, amount numeric, status text, paid_on date, payment_method text,
               student_name text, student_phone text, guardian_name text, guardian_phone text, instrument_name text)
language sql stable security definer set search_path = public as $$
  select i.id, i.reference_month, i.due_date, i.amount, i.status::text, i.paid_on, i.payment_method::text,
         s.name, s.phone, g.name, g.phone, ins.name
    from invoices i
    join enrollments e on e.id = i.enrollment_id
    join students s on s.id = e.student_id
    left join guardians g on g.id = s.guardian_id
    join instruments ins on ins.id = e.instrument_id
   where my_teacher_id() is not null
     and teacher_allowed('invoices_view', false)
     and e.teacher_id = my_teacher_id()
     and i.school_id = current_school_id()
     and (p_month is null or i.reference_month = date_trunc('month', p_month)::date)
     and (p_student is null or e.student_id = p_student)
   order by i.reference_month desc, s.name, i.id;
$$;

create or replace function school_payout_groups(p_month date)
returns table (teacher_id bigint, teacher_name text, status text, paid_on date, payouts bigint, total numeric)
language sql stable security definer set search_path = public as $$
  select t.id, t.name, p.status::text, p.paid_on, count(*), sum(p.amount)
    from payouts p
    join invoices i on i.id = p.invoice_id
    join teachers t on t.id = p.teacher_id
   where my_teacher_id() is not null
     and teacher_allowed('payouts_view_others', false)
     and p.school_id = current_school_id()
     and i.reference_month = date_trunc('month', p_month)::date
   group by t.id, t.name, p.status, p.paid_on
   order by t.name, p.paid_on nulls last;
$$;

create or replace function school_payout_details(p_month date)
returns table (id bigint, amount numeric, status text, paid_on date, teacher_id bigint, teacher_name text,
               student_name text, instrument_name text)
language sql stable security definer set search_path = public as $$
  select p.id, p.amount, p.status::text, p.paid_on, t.id, t.name, s.name, ins.name
    from payouts p
    join invoices i on i.id = p.invoice_id
    join teachers t on t.id = p.teacher_id
    join enrollments e on e.id = i.enrollment_id
    join students s on s.id = e.student_id
    join instruments ins on ins.id = e.instrument_id
   where my_teacher_id() is not null
     and teacher_allowed('payouts_view_others', false)
     and teacher_allowed('payouts_per_student', false)
     and p.school_id = current_school_id()
     and i.reference_month = date_trunc('month', p_month)::date
   order by t.name, s.name;
$$;

revoke execute on function teacher_invoices(date, bigint), school_payout_groups(date), school_payout_details(date) from public, anon;
grant execute on function teacher_invoices(date, bigint), school_payout_groups(date), school_payout_details(date) to authenticated;
