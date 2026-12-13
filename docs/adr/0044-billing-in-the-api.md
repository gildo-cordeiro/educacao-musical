# 0044. Monthly fees, payments and payouts move to the API

- Status: Accepted
- Date: 2026-12-13

## Context

Issue #99 is the first business module to leave the database (ADR 0033), because the automatic Pix planned for later
needs a webhook that reaches the API. Automatic Pix is out of scope for now: payments stay manual.

## Decision

- Two areas in the API (ADR 0034, 0040): `invoices` (list a month, generate a month, record and undo a payment) and
  `payouts` (list a month, mark paid, undo). Plain SQL in repositories through `UserSql`, rules in services, owner only
  (`caller.requireOwner()`), every query filtered by the caller's school. A teacher gets 403, so no amount reaches them.
- The rules moved to Kotlin: due date and first billing month (`InvoiceRules`), the status computed from the due date
  (what `invoices_with_status` did; the view stays for the student profile screen until that module moves), payment date
  not in the future, card fee only for card and below the amount, one payment per invoice, undo answering whether the
  payout was kept, payouts paid with a date not in the future and undone back to pending (removed once their invoice is unpaid).
  "Today" is the school's day (`America/Sao_Paulo`), like `school_today()`.
- Migration 0026 drops `record_payment`, `undo_payment`, `mark_payouts_paid` and `undo_payout_payment`.
- **Stay in the database, with the reason:**
  - `trg_create_payout`: the payout (50% of the full fee, 1 per invoice) follows the invoice's status change, whatever
    changes it. The API only updates the invoice, so the rule has a single place and can't be skipped.
  - `trg_create_first_invoice` and `trg_sync_open_invoices`: they react to `enrollments`, still written by the app
    through `save_enrollment`. They move with the enrollments module (#101).
  - `generate_invoices`: `daily_notifications()` calls it with no login (ADR 0030), so the SQL copy stays. The two
    implementations follow the same rules; the API's tests cover its own, and `invoices_test.sql` the SQL one.
- The app calls the API from `lib/api/billing_api.dart`; `billing_mappers.dart` turns its answers into the maps the
  screens and `lib/domain/` already read, so the student profile screen (still reading `invoices_with_status`) shares them.

## Consequences

- Marking a payment now takes one HTTP call instead of an RPC; errors go through `friendlyError` (ADR 0037).
- The payout rule exists once (trigger); the invoice generation rule exists twice until the daily summary moves to the API.
- The student profile screen still reads invoices from the database; it moves with the students module.
