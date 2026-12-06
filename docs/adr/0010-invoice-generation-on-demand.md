# 0010. Invoices are generated on demand, not by a scheduled job

- Status: Accepted
- Date: 2026-12-06

## Context

Each active enrollment needs one invoice per month. Options: a scheduled job on the 1st
(`pg_cron` in Supabase), a button the owner presses, or generating when the data is needed.
An enrollment created mid-month would otherwise have no invoice until the month is reopened, students
already at the school are entered with old start dates, and fixing a wrong fee should also fix the
invoices not yet paid.

## Decision

- The monthly fees screen will call `generate_invoices(month)` whenever the owner opens a month.
  The function is idempotent, so opening a month again creates nothing new.
- Billing never starts before the month the enrollment was registered (`enrollments.created_at`).
- A trigger on `enrollments` (`trg_create_first_invoice`, migration 0004) creates the first invoice when an
  active enrollment is created: full monthly fee, never due before the start date nor already overdue.
- Editing an enrollment's fee, due day, start date or status updates its open invoices from the current
  month on (`trg_sync_open_invoices`); paid and past invoices are never changed.
- No `pg_cron` job for now.

## Consequences

- No scheduled job to set up or monitor, and nothing to forget: the owner can't look at a month
  without its invoices existing.
- Invoices for a month exist only after someone opens it; reports over months nobody opened must
  call `generate_invoices` first. Calling it for a past month is safe: it never bills before an
  enrollment was registered.
- If push reminders before due dates are added (Phase 2), they need invoices ahead of time,
  and a scheduled job may replace this decision.
