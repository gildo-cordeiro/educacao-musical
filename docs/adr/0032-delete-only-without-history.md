# 0032. Delete only records without history

- Status: Accepted
- Date: 2026-12-07

## Context

The owner had no way to delete a record made by mistake: edit screens only saved, and students, teachers,
slots and enrollments could only be deactivated. Deleting is risky in this schema, because several foreign keys
cascade: deleting a student takes their enrollments, invoices, payouts and attendance with them, and deleting an
enrollment takes its invoices and payouts. Past months' reports and teachers' payouts would change.

## Decision

Edit screens get an "Excluir" action for the owner (students on their profile). Gildo chose to refuse a delete
that would erase history rather than cascade it; the record is deactivated instead:

- An enrollment with a paid invoice or a payout, or a student with either or a marked attendance, is refused by a
  trigger with a message in Portuguese. A payout counts because undoing a payment reopens the invoice but keeps a
  payout already paid to the teacher. Open invoices and unmarked attendance go with the record.
- A deleted student's guardian is deleted too when no other student has them, so no CPF is left unreachable.
- A student linked to a lead is refused until the lead is deleted.
- A teacher with a login is refused, so no profile is left pointing at nothing.
- Deleting a slot first removes its untouched lessons (the ones opening a day creates); a lesson that was held
  or marked keeps the slot, and a slot with students is still refused by `trg_check_slot_change`. This replaces
  ADR 0017's rule that slots are never deleted in the app.
- Instruments, rooms, plans and teachers still in use are refused by their foreign keys, and the app
  shows a message for each screen.

Teachers still delete nothing: RLS gives delete only to the owner.

## Consequences

Mistakes can be undone without touching the SQL Editor, and the financial history can't be erased from the app.
A record with history stays in lists until it's marked inactive (students, teachers, slots) or ended (enrollments). A new table that references students or
enrollments with `on delete cascade` must be checked against these triggers.
