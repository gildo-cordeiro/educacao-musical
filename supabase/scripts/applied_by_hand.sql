-- Shows which migrations were already run by hand, by looking for an object each one creates.
-- Used by mark_applied_by_hand.sh on the first automated push; also safe to run in the SQL Editor.
-- Until the first automated push has run, every new migration needs a row here.
select version, applied from (values
  ('0001', to_regclass('public.profiles') is not null),
  ('0002', exists (select 1 from pg_policies where policyname = 'teacher_read_self')),
  ('0003', exists (select 1 from pg_constraint where conname = 'enrollments_monthly_fee_positive')),
  ('0004', to_regproc('public.first_billing_month') is not null),
  ('0005', exists (select 1 from pg_constraint where conname = 'leads_enrolled_needs_student')),
  ('0006', exists (select 1 from pg_constraint where conname = 'plans_prices_positive'))
) as m(version, applied)
order by version;
