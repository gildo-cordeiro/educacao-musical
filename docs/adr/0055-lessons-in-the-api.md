# 0055. Lessons, attendance, make-ups and holidays in the API

- Status: Accepted
- Date: 2026-12-30

## Context

The site needs the day's lessons, the lesson record, make-ups and holidays (issue #140). The Flutter app does these straight on the database. ADR 0050 already moved opening a day (`POST /lessons/generate`) to the API.

## Decision

- Reading (`GET /lessons`) opens each day of the period first, so the site never sees a day without its lessons, then reads as the user: RLS keeps a teacher to their own lessons.
- Writes call the database functions that already hold the rules (`save_lesson_record`, `schedule_makeup`, `unschedule_makeup`) and the triggers that block attendance before the day, on cancelled lessons and on holidays. Their messages come out as 422 through the error handler. Moving those rules into Kotlin is left to the last step of ADR 0033.
- The service checks the role where the database does not: cancelling a lesson and marking holidays are owner only; a lesson the caller cannot see is 404.
- The period is at most 31 days, which covers the week grid and the day list.
- Restoring a cancelled lesson brings back `held` when every student already has an attendance mark, otherwise `scheduled`, so cancelling never loses the register.

## Consequences

- The site has everything the lessons screens of the app have, without touching the database.
- The rules stay in one place (the database) until ADR 0033's last step; the API tests cover each endpoint for the owner, the lesson's teacher and another teacher.

## Leads

Trial-class leads follow the same rule (issue #140): the API reads and writes them as the user, so RLS keeps a teacher to their own leads and the database trigger still stops a teacher from enrolling one. Converting a lead is the site's job in two calls (create the student, then `PUT /leads/{id}/student`), so the student rules stay in the students module.

## Home

The home screen (issue #140) reads one endpoint, `GET /home`. It composes `LessonService` and `LeadService` instead of repeating their queries, so a teacher still sees only their own lessons and leads, and adds the money totals and the attention list only for the owner. All sums are made in the API; the site only shows them.

## Daily notification

The 8 o'clock summary (`POST /jobs/daily-summary`) now also opens the day's lessons for each school and adds the lessons and trial classes of the day: the administrator gets the count and the trial classes in the same message as the money, and a teacher who is not an administrator gets a second kind of message ("Suas aulas de hoje") with only their own lessons and trial classes. Nothing is sent to someone with nothing to hear, and the day is still marked once per school.

## Student profile

The student's page (issue #140) reads two more endpoints. `GET /students/{id}/lessons` returns the past lessons with the student's attendance, and the same RLS that limits a teacher to their own lessons limits what they read here. `GET /students/{id}/invoices` is owner-only and reuses the invoice shape, so the reminder by WhatsApp is built on the site from the same fields as in the month list.

## Changing your own name

`PUT /profile/name` replaces the `set_my_name` database function the app uses. It follows ADR 0045: the login can't update `profiles`, so the API reads the caller's profile as the user and then writes only that row with `ServiceDatabase.run`, keeping the function's rules (required, at most 60 letters) in the request validation.

## Deleting records

`DELETE /enrollments/{id}` and `DELETE /leads/{id}` complete the deletes the app did straight on the database (teachers, instruments, rooms, plans and students already had theirs). They are owner-only and plain `delete`s as the user, so the history rules of ADR 0032 stay in the database triggers and their messages reach the site as 422 answers. The site asks to confirm and shows that message when the delete is refused.
