# 0043. Forgotten passwords: an administrator's code for phone logins, an e-mail link in the web app

- Status: Accepted. The e-mail link part is replaced by [ADR 0072](0072-password-recovery-by-e-mail-link.md): everyone recovers by an e-mail link sent by our API; the administrator's code stays.
- Date: 2026-12-13

## Context

Gildo asked for **Esqueci a senha** and for showing the password while typing it (issue #78's pull request). Teachers
and the school owner log in with their phone, turned into an address that is never mailed (`<digits>@tel.invalid`,
ADR 0015, ADR 0031), and Supabase can only text a code with a paid SMS provider. Only Gildo has an e-mail login. Before,
a forgotten password was changed in the Supabase dashboard (ADR 0031), and the invite code reached only logins that had
never created a password (ADR 0015).

Supabase's built-in e-mail is free but sends only to members of the Supabase project's team, at most 2 e-mails an hour,
and a free project created after June 2026 can't change its e-mail templates without its own SMTP, so the reset e-mail
carries a link, not a code.

## Decision

- **Phone logins: a code from an administrator.** On a teacher's form, an administrator taps **Gerar código para nova
  senha**. The `invite-teacher` Edge Function, called with `reset: true` for the teacher's current phone login, checks the
  caller as for an invite (administrator role, same school), marks the login `needs_password` and returns a one-time
  recovery code, sent by WhatsApp like an invite. The teacher types it in **Recebi um convite** and creates a new password.
  It costs nothing and needs no new service.
- **E-mail logins: a link, in the web app only.** **Esqueci a senha** sends Supabase's reset e-mail with a link back to
  the web app. The web app uses Supabase's implicit flow, so the link works in any browser, including Safari when the
  request came from the iPhone's home-screen icon; the Android app keeps the PKCE flow and points e-mail logins to the
  web app. When the web app opens with the link, `AuthGate` shows `SetPasswordScreen` (`recoveringPassword`).
- **Password fields** have a button to show and hide what was typed (`PasswordField`).

## Consequences

- An administrator can reset the password of any phone login linked to a teacher in their school, another
  administrator's included, and gets a one-time login code for it. This matches ADR 0041, where administrators already
  give and end each other's roles. A login not linked to a teacher (such as an administrator who doesn't teach) still
  needs the dashboard.
- A teacher whose code was generated is asked for a new password at the next screen change, even if they still know
  the old one, and the teacher list shows the invite as pending until they create it.
- Supabase's **Site URL** and **Redirect URLs** must point to the web app ([production.md](../production.md)), or the
  link opens `localhost`. If the school ever needs e-mail logins beyond the project's team, it needs its own SMTP.
- This refines ADR 0015 (codes also reset passwords; the e-mail login uses Supabase's e-mail) and ADR 0031 (the
  school owner's password can be reset from the app when his login is linked to a teacher).
