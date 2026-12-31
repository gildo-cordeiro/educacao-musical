# 0061. Teacher permissions that widen access go through RLS

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0060](0060-teacher-permissions.md) delivered the switches the API can enforce alone. The remaining 18 widen what a teacher can read or write: other teachers' students, the CPF of a guardian, creating or deleting students, and so on. Today RLS closes all of it, and the API runs every request as the user, so a switch can only open a door that RLS opens too.

## Decision

- RLS stays the floor. Each switch that widens access adds permissive policies, or widens a teacher view, that call `teacher_allowed('<key>', false)` together with `my_teacher_id() is not null` and the caller's school. An administrator is untouched, and a missing row keeps the default (closed). This also holds for anyone who calls Supabase directly.
- The API keeps checking the switch in the service and then queries like any other request. A query that RLS no longer narrows to the teacher's own rows filters explicitly (`is_my_student(s.id)` when the caller may not see everyone).
- Delivered one group at a time, each in its own migration, with the switch becoming `available` only when the API, the policies and the site are ready.
- First group, students (migration 0034): `students_view_others`, `students_manage`, `guardian_cpf_view`, `students_delete`.
  - Managing students shows every student of the school, because a teacher who creates a student has no enrollment with them yet and could not read back what they just saved.
  - Writing a guardian needs reading it, so managing students also lets the database return the guardian's CPF. The API and the site show it only with `guardian_cpf_view`, and a trigger on `guardians` keeps the old CPF (and stores none on insert) for a teacher without `guardian_cpf_view`, so the CPF cannot be overwritten even by a direct call.
  - Deleting is blocked by the history rules of ADR 0032, which run as the database and not as the teacher (`block_student_delete` and `delete_orphan_guardian` became `security definer`); otherwise a teacher would not see another teacher's attendance and could delete it by cascade.
  - A teacher who may manage everyone sees everyone even with `students_view_own` off; the API checks the more open switch first.
  - `teacher_guardians` lists all the school's guardians (still without CPF) once a teacher may view or manage everyone.

## Consequences

- A teacher with `students_manage` reads the CPF of every guardian when calling Supabase directly; the hint on the switch says so.
- Each later group repeats this pattern: new policies, a database test in `supabase/tests/`, the service checks, the site hiding what the switch closes.
