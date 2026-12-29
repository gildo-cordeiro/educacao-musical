# 0021. Lessons are generated when a day is opened

- Status: Accepted; `generate_lessons` replaced by the API in [0050](0050-enrollments-slots-and-lessons-in-the-api.md)
- Date: 2026-12-07

## Context

Teachers need each day's lessons (#13), and attendance, reports (#14) and make-up lessons (#15) are recorded on them.
Lessons come from the weekly slots ([ADR 0017](0017-weekly-slots-saved-with-the-enrollment.md)), but enrollments and slots
change over time: a student joins or leaves, a slot moves to another time or room. A make-up lesson has a date, time and room
of its own and no slot. The owner also needs to cancel a lesson, and a holiday counts as a lesson given (the monthly fee doesn't change).

## Decision

- Like invoices ([ADR 0010](0010-invoice-generation-on-demand.md)), lessons are created on demand: the app calls
  `generate_lessons(date)` whenever a day is opened, by the owner or a teacher. It is idempotent and creates the lessons of every
  active slot that has students on that date. No `pg_cron` job.
- Students on a date follow billing's rule: active enrollments whose start date and registration date are not after it.
- A lesson's students are its `attendance` rows, with `status` null until the teacher marks it. From today on (in Brazil's time zone,
  `school_today()`), opening a day again adds students who joined, removes unmarked students who left, and drops lessons left with
  no students. Past days keep the students they had.
- A lesson stores its own teacher, room, start time and length, copied from the slot; `slot_id` is null for make-up lessons.
  Changing a slot's day, time, length, room, teacher or active flag deletes its upcoming lessons that nobody touched (no attendance marked,
  no report, not cancelled, not a make-up's original); they are recreated from the slot when the day is opened again.
- Holidays are a table of dates (`holidays`) that the owner marks on the day screen. They don't change lesson status: a lesson on a
  holiday that wasn't cancelled counts as given, and reports and payouts must treat it that way.
- Cancelling is the owner's: `status = 'cancelled'`, reversible. Teachers read and update only their own lessons and attendance
  (`teacher_id`), and a trigger stops them from moving or cancelling a lesson. Creating and deleting lessons is left to the owner and
  `generate_lessons`; #15 adds make-ups.

## Consequences

- Nothing to schedule or monitor; a day that nobody opened has no lessons yet, so reports over a period must call
  `generate_lessons` for each day first.
- Enrollments have no end date, so a past day opened for the first time after an enrollment ended misses that student.
  If reports or payouts come to depend on lessons, enrollments need an end date first.
- Editing a slot during the day also resets today's lessons that already happened but have no attendance marked yet;
  the owner usually means the change from today on, and attendance marked earlier protects a lesson.
- A slot can move without rewriting the past, and make-ups fit the same table and screens.
- Lessons already given show the students they had, even after an enrollment ends (although RLS hides an ended student's name
  from the teacher).
