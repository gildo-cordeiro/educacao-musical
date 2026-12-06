# 0015. Teacher logins are created by e-mail invite through an Edge Function

- Status: Proposed
- Date: 2026-12-06

## Context

The owner used to create each teacher's login in the Supabase dashboard and then type the same e-mail on the
teacher's form (issue #34). That is two places and a step he finds tedious. Creating a login for someone else needs
Supabase's secret key, which bypasses RLS and must never ship inside the app. The app has no sign-up screen,
and teachers use Android phones.

## Decision

- An Edge Function, `invite-teacher`, receives the teacher and e-mail from the app and calls Supabase Auth's
  admin invite with the secret key, then links the login to the teacher.
- Who may invite is still decided by the database (ADR 0004, 0005): the function calls `check_teacher_invite`
  and `link_teacher_login` with the caller's own token, so only the owner passes. The secret key is used only for
  the invite and to delete a superseded invite nobody accepted.
- The invite link redirects to a custom-scheme deep link, `educacaomusical://convite`, which opens the Android app.
  The app reads the session from the link (it uses the implicit auth flow because admin invites can't use PKCE) and,
  while the user's metadata has `needs_password`, shows a screen to create a password. Gmail doesn't make
  custom-scheme links clickable, so the e-mail keeps Supabase's https link and only the redirect uses the scheme.
- No web page for setting the password: there is nowhere to host one for free with this private repository.
- Functions are deployed by a GitHub Actions workflow on merge into `main`, like migrations (ADR 0013).
- E-mails go through custom SMTP (a Gmail account), because Supabase's built-in sender only reaches the project's team.

Setup and the full flow: [docs/edge-functions.md](../edge-functions.md).

## Consequences

- The owner adds a teacher, with login, in one place; the list shows when an invite is still pending, and it can be resent.
- The teacher must install the app before opening the invite, and must open it on that phone.
- A few one-time dashboard steps (redirect URL, link lifetime, SMTP, e-mail text) are not in the repository.
- `needs_password` lives in user metadata, which the user can edit; it only decides which screen to show, not access.
- The app now has server code in TypeScript (Deno), checked in CI but without unit tests.
