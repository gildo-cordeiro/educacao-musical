# 0023. Make-up lessons are ordinary lessons linked to the absence

- Status: Accepted
- Date: 2026-12-07

## Context

When a teacher marks a student as "Falta com reposição" ([ADR 0022](0022-attendance-and-report-saved-together.md)), the
make-up is decided case by case: the teacher picks the date, time and room (#15). The make-up must stay linked to the missed
lesson, show on the teacher's day, and take attendance and a report like any lesson. The schema already had
`lessons.makeup_for_id`, and since migration 0013 a lesson keeps its own teacher, room and time without a slot
([ADR 0021](0021-lessons-generated-when-a-day-is-opened.md)).
The owner hasn't said whether a make-up has a deadline or a limit per month; we assume neither.

## Decision

- A make-up is a lesson with no slot whose `makeup_for_id` is the missed lesson. Its only student is the one who missed it
  (one `attendance` row), so each absence gets its own make-up, also in a group class. It has the missed lesson's teacher and length.
- It goes through `scheduled` and `held` like any lesson, so attendance, report and the day's list need nothing new.
  The `makeup` value of `lesson_status` stays unused (ADR 0022 expected #15 to use it).
- `schedule_makeup(lesson, student, date, start, room)` (security definer, because teachers can't insert lessons) is the only way
  to create one. It accepts the missed lesson's teacher or the owner, and only a saved "Falta com reposição". It refuses a past
  date, a time before the missed lesson ends, a holiday, and a teacher, student or room already taken by another lesson that day
  or by a weekly slot whose lesson hasn't been created yet. Calling it again for the same absence moves the make-up.
- A make-up can be moved or undone (`unschedule_makeup`) only while nothing is recorded on it. Once it has a mark or a report,
  the absence keeps its "Falta com reposição" (trigger `trg_check_makeup_absence`); the owner cancelling the make-up frees it.
- The record screen shows, under each saved "Falta com reposição", the make-up or a button to schedule it. The day's list and the
  record screen label a make-up "Reposição da aula de dd/mm/aaaa".

## Consequences

- There is no deadline and no limit on make-ups: any date from today on (the form offers up to a year ahead). A make-up
  given without being scheduled first can't be recorded afterwards. If the owner wants a deadline or a limit, it goes in
  `schedule_makeup`.
- A make-up on a day later marked as a holiday shows "Feriado" like the other lessons of that day.
- A make-up isn't on the weekly schedule (#7), which only shows slots; it shows on the day's lessons.
- Reports and payouts that count lessons must count make-ups once: they are separate lessons, linked to the missed one.
