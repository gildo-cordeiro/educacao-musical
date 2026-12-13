# 0015. Teacher logins are created by an invite code from an Edge Function

- Status: Accepted, partly superseded by [ADR 0049](0049-invites-and-daily-summary-in-the-api.md)
- Date: 2026-12-06

## Context

The owner used to create each teacher's login in the Supabase dashboard and then type the same e-mail on the
teacher's form (issue #34). That is two places and a step he finds tedious. Creating a login for someone else needs
Supabase's secret key, which bypasses RLS and must never ship inside the app. The app has no sign-up screen,
and teachers use Android phones. ADR 0003 chose Supabase so there would be no server to run; an Edge Function is
hosted by Supabase too, so that still holds.

## Decision

- An Edge Function, `invite-teacher`, receives the teacher and e-mail from the app, creates the login with
  Supabase Auth's admin `generateLink` (secret key), links it to the teacher and returns the one-time code
  (`email_otp`) to the app. The owner sends it to the teacher by WhatsApp (or copies it), and the teacher types it,
  with their phone, on the app's **Recebi um convite** screen (`verifyOTP`). No e-mail is sent: Supabase's built-in sender only
  reaches the project's team, and SMTP (tried with Brevo) was one more service to set up and keep working, while
  the school already talks to teachers on WhatsApp.
- A code and not the link `generateLink` also returns: WhatsApp fetches links to build a preview, which would use
  up a one-time link before the teacher taps it. The link and the code share one token, so only the code is sent.
  This also removes the need for a deep link into the app.
- A teacher who used the code but never created a password gets a recovery code instead, which leads to the same screen.
- Who may invite is still decided by the database (ADR 0004, 0005): the function calls `check_teacher_invite`
  and `link_teacher_login` with the caller's own token, so only the owner passes. The secret key is used only to
  make the codes, to mark the user as needing a password, and to delete a superseded invite nobody accepted.
  The code is returned only to the owner and never stored.
- Those SQL functions, and `save_teacher`, let a caller with no login through (for the SQL Editor), which also let
  the publishable key in. Migration 0007 revokes them from `anon`; only logged-in users can call them.
- Teachers log in with their phone, not an e-mail: the app turns it into an address that is never mailed
  (`<digits>@tel.invalid`), because Supabase logins need an e-mail or a paid SMS provider. The owner keeps a real e-mail.
  Changing a teacher's phone moves the same login to the new number, keeping the password.
- (Superseded by ADR 0045: sign-up is now on, with e-mail confirmation.) Public sign-up was turned off in Supabase, so nobody can create a login with a teacher's e-mail before the invite.
- After signing in with the code, while the user's metadata has `needs_password`, the app shows a screen to create a password.
- No web page for setting the password: there is nowhere to host one for free with this private repository.
- Functions are deployed by a GitHub Actions workflow on merge into `main`, like migrations (ADR 0013).

Setup and the full flow: [docs/edge-functions.md](../edge-functions.md).

## Consequences

- The owner adds a teacher, with login, in one place; the list shows when an invite is still pending, and a new code can be made.
- The code works as a one-time password for 24 hours: whoever has it and the phone can log in as the teacher, so it must go
  only to them. The owner could use it too, but the owner already controls every login. Supabase limits verify attempts;
  setting codes to 8 digits (instead of 6) makes guessing impractical.
- The teacher types their phone and a code once; there is no link to tap.
- A few one-time dashboard steps (public sign-up off, code lifetime and length) are not in the repository.
- `needs_password` lives in user metadata, which the user can edit; it only decides which screen to show, not access.
- The app now has server code in TypeScript (Deno), checked in CI but without unit tests.
- The login link is no longer saved in the same transaction as the teacher (ADR 0009): the app calls `save_teacher`
  without an e-mail, then the function links the login. If the invite fails, the teacher is saved without a login
  and the owner saves again.
