# 0022. Attendance and the lesson report are saved together, by the lesson's teacher

- Status: Accepted
- Date: 2026-12-07

## Context

After each lesson the teacher marks every student as present, absent or absent with a make-up, adds a note per student, and
writes a free report (what was covered, progress, homework) (#14). The owner reads every report. A lesson's students are the
`attendance` rows that `generate_lessons` created ([ADR 0021](0021-lessons-generated-when-a-day-is-opened.md)).
An open question was whether a teacher may mark a student who isn't in that lesson's slot; without an answer from the owner yet,
we assume not. Make-up lessons (#15) start from the absences marked "with make-up".

## Decision

- The app saves a lesson with one call, `save_lesson_record(lesson, report, attendance)`, so the report and the attendance are never
  half saved. It runs with the caller's rights (security invoker): RLS lets a teacher record only their own lessons, and the owner any.
- A lesson becomes `held` once every student is marked (a lesson with no students never does). Other statuses
  (`cancelled`, and `makeup` from #15) are left as they are.
- Teachers can't add students to a lesson (no insert policy on `attendance`), and the trigger `trg_check_attendance_change` stops
  anyone but the owner from moving a row to another student or lesson. Students are only added through enrollments and slots.
- Attendance can be marked only from the lesson's day on (Brazil's date), and never on a cancelled lesson or a holiday.
  The same trigger enforces it for every app user, the owner included (not for the service role or migrations); the app
  explains it on the screen and disables the choices.
- A student's note goes with their mark: without a mark it isn't saved, because an unmarked row can still be removed when
  the student leaves (ADR 0021). The report can be written at any time, so a teacher can plan the next lesson ahead.

## Consequences

- The record screen is the same for the owner and the teacher; the owner reaches it from *Aulas do dia*, teachers from
  *Minhas aulas* and the home screen.
- Absences "with make-up" are plain attendance rows (`absent_makeup`) that #15 can list and link to a make-up lesson.
- If the owner later wants teachers to mark a student who isn't enrolled in the slot (a one-off visit), that needs a new rule:
  today only the owner can add an `attendance` row.
- A lesson with a report or a marked student counts as touched, so moving its slot no longer deletes it (ADR 0021).
