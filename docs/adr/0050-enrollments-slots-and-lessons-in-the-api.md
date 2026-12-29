# 0050. Enrollments, weekly slots and opening a day move to the API

- Status: Accepted
- Date: 2026-12-29

## Context

Issue #101 is the next module to leave the database (ADR 0033). Until now the app saved a slot with a plain table
write and an enrollment with `save_enrollment`, and triggers enforced the spot rules. Opening a day called
`generate_lessons`.

## Decision

- Three areas in the API (ADR 0034, 0040): `slots` (`POST /slots`, `PUT /slots/{id}`, `DELETE /slots/{id}`),
  `enrollments` (`POST /enrollments`, `PUT /enrollments/{id}`) and `lessons` (`POST /lessons/generate?date=`).
  Slots and enrollments are owner only; the owner of another school gets 404. Opening a day is open to any role.
- The rules moved to Kotlin, each with the Portuguese message the database used: the plan's classes per week against the
  slots chosen, the slot belonging to the enrollment's teacher, active, with a free spot, and the student having no
  overlapping class (`SlotRules.overlaps`); a slot with students keeping its teacher, staying active and keeping enough
  spots, and not being deleted; an individual slot with 1 spot and a group slot with at least 2. Concurrent enrollments
  for the last spot are serialized by locking the slot row (`for update`) inside the request's transaction.
- Moving a slot (day, time, duration, room, teacher or active) drops its untouched upcoming lessons, and deleting it
  drops all its untouched lessons, in the same transaction as the slot write. "Untouched" is the rule of the SQL function
  `lesson_untouched`, copied into `LessonRepository` because that function is not callable by a login.
- Opening a day does the same steps as `generate_lessons`: create the missing lessons, and from today on remove
  unmarked students who left and lessons left empty and untouched, then create the missing attendance rows. It writes with
  `ServiceDatabase.run`, because a teacher opening a day cannot insert lessons through RLS (the old function was
  `security definer`); it only touches the caller's school, found through the caller's token first (ADR 0045).
- The exclusion constraints that forbid two slots in the same room or with the same teacher at the same time, and the
  capacity check, stay in the database. The API turns the room and teacher conflicts into their own messages.
- Migration 0031 drops `save_enrollment`, `generate_lessons`, the triggers `trg_check_enrollment_slot`,
  `trg_check_slot_change`, `trg_check_enrollment_change`, `trg_reset_upcoming_lessons`, `clear_untouched_lessons_of_slot`
  and the functions only they used.
- **Stay in the database, with the reason:**
  - `trg_create_first_invoice` and `trg_sync_open_invoices`: like `trg_create_payout` (ADR 0044), they follow the
    enrollment's own change, whoever makes it, so the rule has one place.
  - `slot_students_on` and `lesson_untouched`: the make-up and attendance functions still use them; they leave with the
    lessons module.
- The screens read slots and enrollments as before (embedded selects through RLS); only writes and opening a day call the
  API. The reads move with the end of ADR 0033.
- The SQL tests that used the old functions to build data call `test_save_enrollment` and `test_generate_lessons`
  (`supabase/tests/test_helpers.sql`, tests only). The tests of the moved rules are now API tests.

## Consequences

- Saving an enrollment or a slot is one HTTP call, and errors reach the app through `friendlyError` (ADR 0037).
- Writing `slots` or `enrollments` straight through RLS no longer checks spots; the app does not do it, and RLS policies
  go at ADR 0033's last step.
- Deleting a slot with lessons that were given answers 409, which the delete button shows as "in use".
