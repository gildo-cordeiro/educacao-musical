# 0030. Web Push for the owner's daily money summary

- Status: Accepted, partly superseded by [ADR 0049](0049-invites-and-daily-summary-in-the-api.md)
- Date: 2026-12-07

## Context

The owner wants notifications, above all about money: monthly fees due and overdue, and teacher payouts to pay.
The owner uses the web app on an iPhone (ADR 0029). From iOS 16.4, a site added to the home screen can receive
standard Web Push, through a service worker. Issue #32 planned Firebase Cloud Messaging (FCM) for the Android app,
which would need a Firebase project and setup steps; the owner, who receives the money notifications, doesn't use the APK.
Invoices are only created when a month is opened (ADR 0010), and there is no scheduler in the database yet.

## Decision

- Standard Web Push with VAPID keys, sent by a new Edge Function, `push-notifications`, with the
  `@negrel/webpush` library (Web Crypto, made for Deno). No Firebase.
- The VAPID key pair is created by the function on first use and kept in `push_keys`, which no login can read.
  So there is nothing to generate or paste by hand.
- Each browser that allows notifications is a row in `push_subscriptions`, saved with `save_push_subscription`
  for whoever is logged in (a phone can change hands); signing out removes it.
- What to send is decided in SQL: `daily_notifications()` opens the current month, then builds one summary per owner
  with a subscription: fees due today, overdue fees and pending payouts, with counts and totals. Nothing on a day with
  nothing to say. It hands out one summary a day at most (`daily_summary_runs`), and only for the secret key.
- A scheduled GitHub Actions workflow (`daily-summary.yml`) calls the function at 08:00 Brasília. It reads the secret key
  from Supabase with the existing `SUPABASE_ACCESS_TOKEN`, so it needs no new secret. The function is deployed without
  JWT verification and checks the caller itself: the secret key for the summary, a logged-in user for the public key.
- The app's own service worker (`web/sw.js`) only shows notifications; it caches nothing.
- The owner's home shows a card to turn notifications on, or, in a Safari tab, how to add the app to the home screen.

## Consequences

- The owner gets the summary on the iPhone with no Firebase or Apple account, and no setup beyond the merge.
- GitHub may start scheduled runs some minutes late.
- A day is marked as done when the summary is handed to the function, so a failed morning isn't retried;
  the next summary comes the following day. A run before any owner phone is saved doesn't use up the day.
- Each day costs one short GitHub Actions run (under a minute).
- Teachers on the Android APK get nothing yet; FCM for the APK (and teachers' lessons of the day) stays in issue #32.
- Alerts at the moment something happens (a fee paid, a payout made) aren't sent: the owner records those himself.
  They become useful with automatic Pix (issue #28), from the same function.
