\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'rui@test', null);
insert into teachers (name, payout_percentage, pix_key, profile_id) values
  ('Ana', 50, 'pix-ana', '00000000-0000-0000-0000-000000000002'),
  ('Rui', 60, 'pix-rui', '00000000-0000-0000-0000-000000000003');
insert into students (name) values ('Bia'), ('Caio');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
select s.id, 1, t.id, 1, 100, current_date - 40, 10
  from students s join teachers t on (s.name = 'Bia' and t.name = 'Ana') or (s.name = 'Caio' and t.name = 'Rui');
update invoices set status = 'paid', paid_on = current_date, payment_method = 'card', card_fee = 3;

create temp table ids as
select (select id from students where name = 'Bia') as bia, (select id from students where name = 'Caio') as caio;
grant select on ids to authenticated;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from invoices) = 0, 'a teacher never reads the invoices table';
  assert (select count(*) from payouts) = 0, 'a teacher never reads the payouts table';
  assert (select count(*) from teacher_invoices(null, null)) = 0, 'invoices stay closed without the switch';
  assert (select count(*) from school_payout_groups(current_date)) = 0, 'other payouts stay closed without the switch';
  assert (select count(*) from school_payout_details(current_date)) = 0, 'other payouts per student stay closed without the switch';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('invoices_view', true), ('payouts_view_others', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_month date := (select max(reference_month) from teacher_invoices(null, null));
  v_rows int;
begin
  assert (select count(*) from invoices) = 0, 'the switch does not open the invoices table';
  assert v_month is not null, 'with the switch a teacher reads invoices';
  assert (select count(*) from teacher_invoices(null, null) where student_name = 'Caio') = 0, 'a teacher reads only invoices of their own students';
  assert (select count(*) from teacher_invoices(null, (select caio from ids))) = 0, 'asking for the student of another teacher returns nothing';
  assert (select count(*) from teacher_invoices(null, (select bia from ids))) = (select count(*) from teacher_invoices(null, null)), 'a teacher reads the invoices of their own student';
  assert (select count(*) from teacher_invoices(v_month + 400, null)) = 0, 'the month filter applies';
  assert (select count(*) from teacher_invoices(v_month, null)) = 1, 'one invoice in the month';
  assert (select payment_method from teacher_invoices(v_month, null)) = 'card', 'the payment method is readable';
  update invoices set status = 'open';
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'invoices stay read only';
  assert (select count(*) from school_payout_groups(v_month)) = 2, 'with the switch a teacher reads payout totals of every teacher';
  assert (select count(*) from school_payout_details(v_month)) = 0, 'per student values stay closed without their own switch';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
insert into teacher_permissions (permission, enabled) values ('payouts_per_student', true);
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_month date := (select max(reference_month) from teacher_invoices(null, null));
begin
  assert (select count(distinct teacher_name) from school_payout_details(v_month)) = 2, 'with both switches a teacher reads the payouts of every teacher by student';
  assert (select count(*) from school_payout_details(v_month) where student_name = 'Caio' and teacher_name = 'Rui') = 1, 'the student of another teacher shows in the details';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert (select count(*) from teacher_invoices(null, null)) = 0, 'an owner uses the tables, not the teacher functions';
  assert (select count(*) from school_payout_groups(current_date)) = 0, 'an owner uses the tables, not the teacher functions';
end $$;

\echo 'teacher_finance_permissions_test: OK'
