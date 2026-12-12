# 0004. Authorization with Row Level Security

- Status: Accepted; teacher access to `teachers` amended by 0009; enrollments and guardians by 0024; to be superseded by 0035 (Proposed) at the last step of ADR 0033 (authorization moves to the API)
- Date: 2026-12-06

## Context

There are two roles: the owner and teachers. Finances and teacher pay
must be visible only to the owner. A student's special needs field is health data (LGPD) and
should be seen only by the owner and that student's teacher. The app connects to the database
directly with a public key, so hiding things in the UI is not enough.

## Decision

Enable PostgreSQL Row Level Security on every table:

- The owner can read and write everything (`is_owner()`).
- A teacher can read basic data (instruments, rooms, plans, teachers), their own slots, enrollments,
  students with an active enrollment with them, and their guardians.
- A teacher can create and update classes and attendance only for their own slots.
- Invoices and payouts have no teacher policy, so teachers see nothing there.

Helper functions (`is_owner`, `my_teacher_id`, `is_my_student`, `is_my_slot`) are
`security definer` so policies don't recurse.

## Consequences

- Rules hold even if the app has a bug or someone calls the API directly.
- Every new table needs RLS enabled and its policies, reviewed in the migration.
- A teacher's login must be linked to their row in `teachers` (`link_teacher_login`), or they see no students.
