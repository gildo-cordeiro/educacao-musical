# 0065. Teachers managing their own weekly slots

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0062](0062-teacher-enrollment-permissions.md) left `keep_slot_for_teachers` refusing any change to a slot made by a teacher, "until the slots switch exists". `slots_manage` is that switch, the last agenda switch that can be enforced today, after the ones of [ADR 0064](0064-teacher-agenda-permissions.md).

## Decision

- With `slots_manage` (off by default) a teacher creates, edits and deletes their own weekly slots, never another teacher's: the API forces `teacherId` to the teacher's own id and a slot of someone else answers 404; the policies check `teacher_id = my_teacher_id()` on insert, update and delete, so a slot cannot be handed over either.
- Migration 0038 adds those policies and changes `keep_slot_for_teachers` to refuse a change only without the switch (its message is now the standard "O administrador não liberou isso para o seu perfil.").
- `protect_slot_delete`, a `security definer` trigger, refuses a teacher deleting a slot that has an active enrollment, because the foreign key from `enrollment_slots` would delete those rows silently and a teacher cannot see every enrollment.
- The API counts the spots taken in a slot with `slot_taken_spots`, a `security definer` function (for the owner or the slot's own teacher), because a teacher with `slots_manage` and without the enrollment switches cannot read enrollments, and would otherwise count zero and deactivate a slot with students.
- Clearing the untouched lessons of a changed or deleted slot is the `security definer` function `clear_untouched_lessons_of_slot` (for the owner, or the slot's teacher with `slots_manage`), called inside the same transaction as the slot write, as a teacher has no delete policy on lessons.
- Deleting a slot locks it first, so an enrollment made at the same time cannot slip in between the check and the foreign key's cascade. Like the owner today, a teacher deleting a slot also drops the links of ended enrollments.
- The site shows the new-slot button, the calendar click and the edit buttons to a teacher only for their own slots, and the form has no teacher field.

## Consequences

- With `lessons_delete` still unavailable (ADR 0064), a teacher cannot delete a lesson, but deleting or moving a slot clears its untouched lessons.
- A teacher cannot enroll students from the calendar yet: "Matricular aluno aqui" stays with the administrator.
