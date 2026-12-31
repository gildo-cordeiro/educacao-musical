# 0066. Teachers reading invoices and the payouts of others

- Status: Accepted
- Date: 2026-12-31

## Context

The invoices screen and the payouts screen are the administrator's ([ADR 0060](0060-teacher-permissions.md)): a teacher has no policy on `invoices` or `payouts` and only reads their own payout totals through `my_payout_groups` and `my_payout_details`. Two switches stayed "em breve": `invoices_view` and `payouts_view_others`. Both only read; recording or undoing a payment and generating invoices stay with the administrator.

## Decision

- With `invoices_view` (off by default) a teacher reads the invoices of the students of their own enrollments, month by month or per student. The tables stay closed: the read goes through `teacher_invoices(month, student)`, a `security definer` function that checks the switch and filters by `my_teacher_id()`, so a teacher never sees the invoice of a student of another teacher.
- That answer carries the amount, due date, status and payment method, never the card fee, the payout or what stays with the school; the API sends `cardFee` 0 and `schoolNet` null, and the site hides the "Fica para a escola" card, the payment buttons and the WhatsApp reminder for a teacher.
- With `payouts_view_others` (off by default) a teacher reads the payouts of every teacher of the school through `GET /payouts`. Without `payouts_per_student` they come only as one total per teacher, status and payment day (`school_payout_groups`), shown as "N repasses": the amount of one student's payout would reveal the monthly fee, the reason `payouts_per_student` exists ([ADR 0060](0060-teacher-permissions.md)). With it, the list is per student (`school_payout_details`). Marking as paid, undoing and the Pix key stay with the administrator.
- The three functions are listed in `access_rules_test.sql`, with the anonymous denial, as the other `security definer` functions are.
- On the site, *Mensalidades* and *Repasses* appear to a teacher only with the matching switch (as "Mensalidades dos meus alunos" and "Repasses dos professores"), reusing the administrator's screens without their actions, and the student's *Mensalidades* tab follows `invoices_view`.

## Consequences

- A day with a single payout still reveals one payout, the same accepted trade-off as in ADR 0060.
- The site and the app still read Supabase directly until ADR 0033's last step, so these switches bind the API and the three functions, not the tables the Flutter app reads.
- The rows of the totals view carry synthetic negative ids, because they are not payouts.
