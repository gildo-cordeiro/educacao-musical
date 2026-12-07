-- ensure_first_invoice is only meant for the enrollment triggers, but like every function it was
-- executable by anyone, so a teacher (or the publishable key alone) could insert invoices past RLS.
revoke execute on function ensure_first_invoice(enrollments) from public, anon, authenticated;

-- Teachers must not read enrollment fees or the guardian's CPF (issue #62, ADR 0024). Column grants can't
-- tell the owner from a teacher (both are `authenticated`), so teachers lose the base tables and read
-- these views instead. They run with the view owner's rights, which skips RLS: the where clause is the rule.
drop policy teacher_read_enrollments on enrollments;
drop policy teacher_read_guardians on guardians;

create view teacher_enrollments with (security_barrier) as
select id, student_id, instrument_id, teacher_id, plan_id, start_date, due_day, status, created_at
  from enrollments
 where teacher_id = my_teacher_id();

create view teacher_guardians with (security_barrier) as
select g.id, g.name, g.phone
  from guardians g
 where exists (select 1 from students s where s.guardian_id = g.id and is_my_student(s.id));

revoke all on teacher_enrollments, teacher_guardians from public, anon, authenticated;
grant select on teacher_enrollments, teacher_guardians to authenticated;
