# 0070. The app's calendar replaces Aulas do dia, Horários and Agenda

- Status: Accepted; its last point (the teacher's home list stays) is replaced by [ADR 0071](0071-app-home-shows-the-day-summary.md)
- Date: 2026-12-31

## Context

The Android app had three entries for the same week: *Aulas do dia* (lessons of one day), *Horários* (a list of weekly slots) and *Agenda* (a read-only grid of slots by teacher or room). The site already has one calendar, *Aulas e agenda*, that does all three and moves a single lesson ([ADR 0057](0057-agenda-calendar-replaces-slots-screen.md), [ADR 0059](0059-move-a-single-lesson.md)). The owner approved the same screen for the app, in the app's dark gold theme, on 2026-12-31.

The app also did not know what the administrator allowed a teacher to do: only the API checked, and the buttons were always there.

## Decision

- One screen, `calendar_screen.dart`, with Dia (a time grid, entries side by side when they overlap), Semana (a list per day), Mês (a month grid with a dot on the days that have classes, and the day's list below) and Lista (the old day list, with the state of each lesson). The owner also has *Marcar feriado* in Dia and Lista. The menu has *Aulas e agenda* for the owner and *Minha agenda* for a teacher; the three old entries and their screens go away.
- The entries and the rules that pick them (which lessons and free slots a day shows, side-by-side placement, the 31-day split of a period, what a person may do with a lesson) are pure functions in `lib/domain/calendar.dart`, ported from the site's `lib/calendar.ts`, so they are unit-tested.
- A lesson is gold (with the repeat icon when it comes from a weekly slot), a make-up or a moved lesson is light gold, a free slot is dashed, a cancelled or moved-away lesson is grey and struck through. Tapping one opens a bottom sheet: *Registrar aula* (the existing record screen, which also schedules make-ups), *Mover só esta* (`move_lesson_screen.dart`, `POST /lessons/{id}/move`), *Cancelar só esta* or *Reativar aula*, *Desfazer* for a moved lesson (`DELETE /lessons/{id}/move`) and *Editar horário fixo*, which opens the slot form. A "+" button creates a slot; a free slot opens the same sheet with *Editar horário*.
- The app reads `permissions` and `teacherId` from `GET /profile` into `Access` (`lib/domain/access.dart`) and shows a button only when the person may use it: the owner everything; a teacher `attendance_record` ([ADR 0060](0060-teacher-permissions.md)), `makeup_schedule`, `lessons_move_own`, `lessons_move_others`, `lessons_cancel`, `slots_manage` and `agenda_view_others` as in [ADR 0064](0064-teacher-agenda-permissions.md) and [ADR 0065](0065-teacher-slot-permissions.md), and a slot only when it is their own. The API still checks every action; the buttons only hide what would be refused. A teacher without a teacher record owns nothing.
- Filters (a sheet): the teachers of what is loaded (only with `agenda_view_others`), free slots, and deactivated slots (owner).
- The lesson list of a teacher's home screen stays as it was.

## Consequences

- One place shows the week, the free spots and the lessons in the app too, and the menu has two entries less.
- *Matricular aluno aqui* (on the site's free slot and group lesson cards) is not in the app yet; enrollments are still made from *Matrículas*.
- The room filter of the old *Agenda* is gone; the site's calendar does not have it either.
- Moving and cancelling follow the site's rules: nothing already given, recorded or cancelled can be moved, and a make-up cannot be moved.
