# 0064. Teachers viewing, cancelling and moving lessons of the agenda

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0060](0060-teacher-permissions.md) listed five agenda switches. Three of them have something to enforce today: `agenda_view_others`, `lessons_cancel` and `lessons_move_others`. `lessons_delete` and `slots_manage` stay "em breve": the app has no way to delete a lesson, and teachers managing slots is the next group.

## Decision

- `agenda_view_others` (off by default) opens the read policies of `lessons`, `attendance`, `slots` and `enrollment_slots` to every row of the school. It opens only reading: recording attendance, scheduling make-ups and cancelling stay on the teacher's own lessons, which the API checks (403 "Você só pode fazer isso nas suas próprias aulas.") because the policies for writing are still the old ones.
- The names of other teachers cannot come from the `teachers` table, which holds the payout percentage and stays readable only by its owner row. The queries of lessons and slots call `teacher_name_of`, a `security definer` function that returns the name for the owner, for the teacher themselves, and for any teacher with `agenda_view_others`.
- Student names in the lessons of others still come through the students policies, so they show as "Aluno" unless the teacher can also see those students.
- `lessons_cancel` (off by default) lets a teacher cancel and bring back their own lessons. The trigger `check_lesson_change` enforces it in the database; changing the day, the time or the room still belongs to the administrator.
- Moving one lesson runs with the service role (ADR 0059), so the API is the only check: a teacher moves their own lessons with `lessons_move_own` and another teacher's with `lessons_move_others`. They can only reach another teacher's lesson through `agenda_view_others`, so `lessons_move_others` alone does nothing.
- The home screen of a teacher lists only their own lessons, whatever the agenda switch says.
- `lessons_delete` stays unavailable. Teachers never had a delete policy on lessons, so nothing changes.

## Consequences

- The calendar shows the filter by teacher to anyone with `agenda_view_others`; the record, make-up and cancel buttons appear only on a teacher's own lessons.
- A teacher with `agenda_view_others` reads the attendance rows of other teachers' lessons directly from Supabase; the switch binds through the API only, as in ADR 0060.
