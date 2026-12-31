# 0011. Teachers record only the trial class result

- Status: Accepted; the trigger was replaced and the rule made configurable by [ADR 0063](0063-teacher-lead-permissions.md)
- Date: 2026-12-06

## Context

Issue #8 tracks leads (people interested in classes) and their free trial class. The owner
registers the lead and picks the teacher; the teacher gives the class and knows how it went.
ADR 0004 already lets a teacher read and update the leads assigned to them, but an RLS policy
can't limit *which columns* change, so a teacher could also reschedule, rename, hand the lead to
another teacher or mark it as enrolled.

## Decision

Migration `0005_lead_rules.sql` adds:

- A `before update` trigger on `leads` (`guard_teacher_lead_update`). For anyone other than the
  owner, only `status` may change, and never to or from `enrolled`. Updates without a logged-in
  user (SQL Editor, service role) are not checked. Errors are in Portuguese.
- A check that an `enrolled` lead has a `student_id`, so "enrolled" always points to a real student.
- An index on scheduled trial classes by date, for the upcoming list.

Converting a lead is done by the owner in the app: the student form opens pre-filled from the
lead, and saving it creates the student and marks the lead as enrolled with that student's id.
Then the enrollment form opens with the new student, the lead's instrument and teacher chosen.

## Consequences

- Teachers can set a trial class to attended, gave up or back to scheduled from their own list,
  and nothing else.
- Any future column on `leads` that teachers should edit needs the trigger updated.
- Creating the student and marking the lead are two requests. If the second fails, the owner sees
  an error with the form still open; tapping Salvar again updates the student already created
  instead of making a duplicate, and retries marking the lead.
