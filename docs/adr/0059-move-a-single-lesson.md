# 0059. Moving a single lesson

- Status: Accepted
- Date: 2026-12-30

## Context

The calendar of ADR 0057 could only cancel one day or make up an absence. Changing one lesson to another day, time or room meant editing the weekly slot, which changes every week (issue #174).

## Decision

- `POST /lessons/{id}/move` (`date`, `startTime`, `roomId`) moves one lesson; `DELETE /lessons/{id}/move` undoes it. The teacher stays and the lesson keeps its length and students.
- The day the lesson leaves stays as a cancelled lesson of its slot, so opening that day never recreates it. The new day is a lesson with no slot and `moved_from_id` pointing back (migration 0032), with the same students as unmarked attendance. Moving a moved lesson again changes that lesson in place and the original stays cancelled.
- Who: the owner, or the teacher of the lesson (a lesson the caller cannot see is 404). The writes run with `ServiceDatabase` after the service has read the lesson as the caller, because a teacher cannot change a lesson's day or cancel it under RLS and `trg_check_lesson_change`; the service holds the rules (the same pattern as opening a day, ADR 0050).
- Refused with 422: a cancelled lesson, a make-up (it has its own *Remarcar*), a lesson with a report, attendance or a make-up, a lesson that already ended, a new time in the past, a holiday, a date more than a year ahead, the same day, time and room, and a teacher, student or room already busy at that time. An unknown room is 404. The new day is opened first, so a weekly lesson not yet created counts as busy.
- Undoing (`DELETE` takes the id of either lesson) deletes the moved lesson and brings the original back, unless something was recorded on the moved one or on the original, the original lesson already ended, its day became a holiday or its time was taken meanwhile. While a lesson is moved, cancelling or restoring the original is refused until the move is undone. Cancelling the moved lesson is allowed and leaves the original cancelled; the undo still works.
- Moves are serialized per school with a transaction advisory lock and the lesson row is locked and read again inside it, so two requests cannot create two moved lessons or take the same time (`moved_from_id` is also unique). The migration adds `moved_from_id` to `trg_check_lesson_change`, so a teacher cannot set it straight on the database.
- The calendar shows the original day as a cancelled entry with "Movida para dd/mm" and the new one as a lighter gold entry with an arrow, next to *Aula movida (só neste dia)* in the legend. Both cards offer the undo.

## Consequences

- Fees and payouts do not change: they come from the invoice, not from the lessons. The home and the day's lists count the lesson once, on the new day, because the original is cancelled.
- Dragging a lesson in the grid is left for a later step and will call the same endpoint.
- The consequence of ADR 0057 that a single lesson could not be moved no longer holds.
- Deleting the original lesson of a move leaves the moved one as a lesson with no slot (`on delete set null`).
