# 0024. Teachers read enrollments and guardians through views without the fee and the CPF

- Status: Accepted; the views are to be dropped by 0035 (Proposed) at the last step of ADR 0033, when the rule moves to the API
- Date: 2026-12-07

## Context

RLS filters rows, not columns. Teachers could read `enrollments.monthly_fee` and `guardians.cpf` of their
own students straight from the API, although the app hides them (issue #62). ADR 0004 says hiding financial
data on screen is not enough, and the CPF is personal data (LGPD). Gildo decided that teachers must not see
the monthly fee.

Column grants don't help: the owner and the teachers all use the same PostgreSQL role, `authenticated`.
Moving the two columns to owner-only tables would change every owner screen and the billing triggers.

## Decision

Migration `0017_hide_fee_and_cpf_from_teachers.sql` drops the teacher policies on `enrollments` and
`guardians`, so teachers read no rows of those tables. They read two views instead:

- `teacher_enrollments`: all their own enrollments, ended ones included, every column except `monthly_fee`.
- `teacher_guardians`: `id`, `name` and `phone` of the guardians of their active students (through `is_my_student`).

The views run with their owner's rights (no `security_invoker`), so the `where` clause, not RLS, limits the
rows. They are `security_barrier`, so a caller's filter can't run before that clause and reveal hidden rows.
They are read-only for `authenticated` and closed to `anon`. The owner keeps using the tables.

## Consequences

- Teacher screens query `teacher_enrollments` and `teacher_guardians`, e.g. `guardian:teacher_guardians(name, phone)`.
  PostgREST embeds them through the base tables' foreign keys.
- A teacher query on `enrollments` or `guardians` returns no rows (an embed returns null) instead of an error,
  so a teacher screen that forgets the views fails silently.
- `access_rules_test.sql` allows exactly these two views without `security_invoker`. A new view like them
  must be added there, with its filter tested.
- Supabase's database advisor flags views without `security_invoker`; for these two it is intended.
