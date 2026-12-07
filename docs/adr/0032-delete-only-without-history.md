# 0032. Delete only records without history

- Status: Accepted
- Date: 2026-12-07

## Context

The owner had no way to delete a record made by mistake: edit screens only saved, and students, teachers,
slots and enrollments could only be deactivated. Deleting is risky in this schema, because several foreign keys
cascade: deleting a student takes their enrollments, invoices, payouts and attendance with them, and deleting an
enrollment takes its invoices and payouts. Past months' reports and teachers' payouts would change.

## Decision

Edit screens get an "Excluir" action for the owner (students on their profile). The database refuses a delete
that would erase history, and the record is deactivated instead (Gildo's choice):

- An enrollment with a paid invoice, or a student with a paid invoice or a marked attendance, is refused by a
  trigger with a message in Portuguese. Open invoices and unmarked attendance go with the record.
- A student linked to a lead is refused until the lead is deleted.
- A teacher with a login is refused, so no profile is left pointing at nothing.
- Deleting a slot first removes its untouched lessons (the ones opening a day creates); a lesson that was held
  or marked keeps the slot.
- Instruments, rooms, plans, teachers and slots still in use are refused by their foreign keys, and the app
  shows a message for each screen.

Teachers still delete nothing: RLS gives delete only to the owner.

## Consequences

Mistakes can be undone without touching the SQL Editor, and the financial history can't be erased from the app.
A record with history stays in lists unless it's marked inactive. A new table that references students or
enrollments with `on delete cascade` must be checked against these triggers.
