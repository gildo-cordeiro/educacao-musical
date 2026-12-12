# 0005. Business rules in the database

- Status: Accepted; rules in SQL functions and triggers move to the API by 0033, check constraints by 0034 (exclusion constraints stay)
- Date: 2026-12-06

## Context

Some rules must never be broken, whatever screen or device changes the data:
no double-booked rooms or teachers, a teacher payout for each paid fee, and old fees that
don't change when prices go up.

## Decision

Keep these rules in PostgreSQL:

- **No double booking**: exclusion constraints on `slots` over (room, weekday, time range)
  and (teacher, weekday, time range), using `btree_gist`.
- **Payout on payment**: a trigger on `invoices` creates a `payouts` row with the teacher's
  percentage when an invoice becomes paid, and deletes it (if not yet paid out) when un-paid.
- **Monthly invoices**: `generate_invoices(month)` creates invoices for active enrollments; due day falls
  back to the month's last day.
- **Overdue is computed**, not stored: view `invoices_with_status`.
- **Price is frozen** in `enrollments.monthly_fee` and copied to each invoice.

## Consequences

- The app stays simple, and data stays consistent across devices.
- Errors from these rules reach the app as database errors and must be shown in plain Portuguese.
- Logic is split between Dart and SQL; SQL changes need a new migration file.
