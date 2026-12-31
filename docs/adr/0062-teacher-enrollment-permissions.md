# 0062. Teachers creating and ending their own enrollments

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0061](0061-teacher-permissions-through-rls.md) opened the students group. The enrollment switches (`enrollments_manage`, `enrollments_end_delete`, `enrollment_fee_view`) are harder: an enrollment links a student, a plan, a fee and weekly slots, and since migration 0031 the slot rules live in the API, which runs as the teacher and therefore sees only the teacher's own slots.

## Decision

- A teacher manages only their own enrollments, on their own slots (`teacher_id = my_teacher_id()` in the policies). Enrolling a student with another teacher stays an administrator task.
- Creating or editing needs `enrollments_manage`; ending an enrollment (status `ended`) also needs `enrollments_end_delete`, and so does deleting it. The history rules of ADR 0032 still block deleting an enrollment with a paid invoice: `block_enrollment_delete` became `security definer`, because a teacher cannot see invoices and payouts and the cascade would delete them.
- A trigger on `enrollments` (`protect_enrollment_for_teachers`) enforces this for any caller, not only the API: without `enrollment_fee_view` the fee is always the plan price (insert) or the current one (update), a status change needs `enrollments_end_delete`, and any other column change needs `enrollments_manage`.
- The fee: a teacher without `enrollment_fee_view` neither sees nor types it. A new enrollment takes the plan price for the instrument's tier (as the form suggests to the administrator); editing keeps the current fee. This was chosen by the project coordinator, not yet confirmed by the owner, and is easy to change.
- Reading the enrollments table directly (policy `teacher_read_own_enrollments`) is needed for `insert ... returning` and for locking, so a teacher with any of these switches can read the fee of their own enrollments by calling Supabase directly; the API and the site show it only with `enrollment_fee_view`. For the same reason the student of an own enrollment stays visible after it ended, so the enrollment does not vanish from the teacher's list.
- The API locks a slot before counting its spots, which needs an UPDATE policy; a trigger (`keep_slot_for_teachers`) refuses any real change to a slot made by a teacher, unless the administrator allowed `slots_manage` ([ADR 0065](0065-teacher-slot-permissions.md)).
- The check that a student has no other class at the same time reads other teachers' slots, which RLS hides, so it moved into the `security definer` function `student_booked_spans`, used for every role; a teacher can call it only with `enrollments_manage`.
- `GET /profile` returns `teacherId`, which the site uses to pre-fill the teacher in the form, because teachers cannot list teachers.

## Consequences

- The enrollment form for a teacher has no teacher, fee or "ativa" fields (the last one only with `enrollments_end_delete`).
- Letting a teacher enroll with other teachers' slots would need a new read of their slots and is not part of this group.
