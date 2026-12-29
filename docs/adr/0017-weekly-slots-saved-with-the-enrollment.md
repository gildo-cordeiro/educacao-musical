# 0017. Weekly slots are saved together with the enrollment

- Status: Accepted; slot deletion superseded by [0032](0032-delete-only-without-history.md); the SQL function and triggers by [0050](0050-enrollments-slots-and-lessons-in-the-api.md)
- Date: 2026-12-07

## Context

Each enrollment takes one fixed weekly slot per class of its plan (Start 1, Comfort 2, Intensivo 3), and
agenda, today's classes and attendance (#7, #13, #14) are built on those slots. A slot belongs to one teacher
and one room, lasts one hour, and is individual (1 spot) or a group (2 or more spots, set by the owner per slot).
The owner may pick an existing slot or create a new one while filling in the enrollment.

The rule "number of slots = classes per week" spans several `enrollment_slots` rows, so a row trigger can't check it,
and saving the enrollment and its slots in separate requests could leave an enrollment without slots
(and a retry would create a second enrollment and a second invoice).

The school owner hasn't yet confirmed that a student's time is always the same every week, nor how many spots a group has
(questions in #24). We assume fixed weekly times and let the owner set the spots on each group slot.

## Decision

- The app saves an enrollment with the SQL function `save_enrollment(...)`, which writes the enrollment and replaces its
  slots in one transaction. It runs with the caller's rights, so RLS still applies, and it checks the slot count against
  the plan for active enrollments. Ended enrollments keep their slots for history, but don't take a spot.
- Row rules live in triggers, so they hold for any write: a slot must be the enrollment's teacher's, active, not full
  (counting only active enrollments) and not overlap another class of the same student (`trg_check_enrollment_slot`);
  a slot with students can't change teacher, be deactivated, lose spots below its students, or be deleted
  (`trg_check_slot_change`); changing an enrollment's teacher, student or status re-checks the slots it keeps
  (`trg_check_enrollment_change`).
- Double booking of a room or teacher is the existing exclusion constraints, renamed to `slots_room_conflict` and
  `slots_teacher_conflict` so the app can show a message in Portuguese.
- Slots are never deleted in the app, only deactivated, because lessons will point to them.

## Consequences

- One request saves the enrollment; a failure leaves nothing half saved.
- Enrollments saved before this change have no slots: the owner has to pick them the next time the enrollment is edited.
- If the owner later says times can change from week to week, that becomes a lesson-level change (#7), not a new slot model.
