# 0004. Authorization with Row Level Security

- Status: Accepted
- Date: 2026-12-06

## Context

There are two roles: the owner (`dono`) and teachers (`professor`). Finances and teacher pay
must be visible only to the owner. A student's special needs field is health data (LGPD) and
should be seen only by the owner and that student's teacher. The app connects to the database
directly with a public key, so hiding things in the UI is not enough.

## Decision

Enable PostgreSQL Row Level Security on every table:

- The owner can read and write everything (`eh_dono()`).
- A teacher can read basic data (instruments, rooms, plans, teachers), their own slots, enrollments,
  students with an active enrollment with them, and their guardians.
- A teacher can create and update classes and attendance only for their own slots.
- Fees and payouts have no teacher policy, so teachers see nothing there.

Helper functions (`eh_dono`, `meu_professor_id`, `aluno_eh_meu`, `horario_eh_meu`) are
`security definer` so policies don't recurse.

## Consequences

- Rules hold even if the app has a bug or someone calls the API directly.
- Every new table needs RLS enabled and its policies, reviewed in the migration.
- A teacher's login must be linked to their row in `professores`, or they see no students.
