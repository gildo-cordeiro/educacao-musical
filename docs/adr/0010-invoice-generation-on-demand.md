# 0010. Invoices are generated on demand, not by a scheduled job

- Status: Accepted
- Date: 2026-12-06

## Context

Each active enrollment needs one invoice per month. Options: a scheduled job on the 1st
(`pg_cron` in Supabase), a button the owner presses, or generating when the data is needed.

## Decision

- The monthly fees screen calls `generate_invoices(month)` whenever the owner opens a month.
  The function is idempotent, so opening a month again creates nothing new.
- A trigger on `enrollments` (`trg_create_first_invoice`, migration 0004) creates the first invoice when an
  active enrollment is created: full monthly fee, for the start month (or the current month if back-dated),
  never due before the start date (decided by Gildo, 2026-12-06).
- Editing an enrollment's fee, due day or start date updates its open invoices from the current month on.
- No `pg_cron` job for now.

## Consequences

- No scheduled job to set up or monitor, and nothing to forget: the owner can't look at a month
  without its invoices existing.
- Invoices for a month exist only after someone opens it; reports over months nobody opened must
  call `generate_invoices` first.
- If push reminders before due dates are added (Phase 2), they need invoices ahead of time,
  and a scheduled job may replace this decision.
