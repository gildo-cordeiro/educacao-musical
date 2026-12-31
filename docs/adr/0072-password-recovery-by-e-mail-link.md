# 0072. Password recovery by an e-mail link, one e-mail per person, sent through Brevo

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0043](0043-password-reset.md) left **Esqueci a senha** working only for e-mail logins (Gildo's), and only in the web app, through Supabase's own e-mail. Everyone else logs in with a phone, turned into an address that is never mailed (`<digits>@tel.invalid`), and had to ask an administrator for a code. Gildo asked that anyone can recover a password from the phone ("recuperar senha usando o celular"), without paying for SMS or WhatsApp, "como o Spendly fez", with Brevo, and that each person has a single e-mail ("vamos ter apenas um email mesmo"). He also asked that every user can update their own data on the site and in the app.

Supabase's built-in e-mail only reaches members of the project's team, at most 2 an hour on any plan, so it can't serve the school. Brevo's transactional API has a free plan (300 e-mails a day) and Spendly already uses it in production.

## Decision

- **The API makes and sends the link.** `POST /password-reset/request` takes an e-mail or a phone, finds the login, and e-mails a link to the person's one e-mail. The token is 32 random bytes (Base64URL); only its SHA-256 is stored (`password_reset_tokens`, migration 0043), it is valid for 1 hour and works once. `POST /password-reset/confirm` consumes it with one atomic `UPDATE ... RETURNING`, puts it back if the password could not be saved, sets the password through Supabase's admin API (also clearing `needs_password`) and ends the person's other sessions. The same pattern as Spendly's.
- **One e-mail per person.** An e-mail login (Gildo's) is its own e-mail. A phone login has a contact e-mail in `profile_emails`, confirmed by a link (24 hours) before it can receive a reset link. The profile shows a single **E-mail**.
- **The request never tells whether an account exists.** It always answers 202 with the same text, sends from a separate thread so the response time says nothing, waits 1 minute between links for the same account (database clock) and allows 5 requests an hour and 10 confirmations per 15 minutes per IP (`RateLimiter`, in memory: the last `X-Forwarded-For` entry, which Cloud Run adds). Limits are per instance, which is enough for a school with at most 2 instances.
- **Changing the login asks for the current password** (checked with Supabase's password grant). A new phone must not belong to another login, and `teachers.phone` follows it. A new e-mail for an e-mail login only becomes the login after the link at the new address is opened, so a typo can't lock the person out. A changed password or login ends the other sessions.
- **The link opens the site** (`/redefinir-senha`, `/confirmar-email`, from `SITE_URL`) from the Android app too. The confirmation page needs a tap on **Confirmar e-mail**, so mail scanners that open links don't use up the token.
- **Brevo** is called by `BrevoEmailSender` (`POST /v3/smtp/email`, header `api-key`). The key is the Secret Manager secret `api-brevo-api-key`; the verified sender is the GitHub variable `BREVO_SENDER_EMAIL`. Without them the API sends nothing: a reset request still answers 202, an e-mail change answers 503 with a plain message.
- **Meu perfil** (site `/perfil`, app screen) holds name, phone (phone logins), e-mail and password. An **Início** notice asks phone logins without a confirmed e-mail to add one, and stays quiet for 30 days after **Agora não**.
- The administrator's code in **Professores** stays for people with no e-mail.
- The reset link and the token are never logged.

## Consequences

- Anyone with an e-mail can recover the password on their own, at no cost, on the site and in the app. Until a phone login has a confirmed e-mail, only the administrator's code works.
- Whoever controls a person's mailbox can reset their password, as in any e-mail recovery; the confirmed-e-mail rule and the current-password check keep another person from pointing the link to a mailbox of theirs.
- The free Brevo plan limits the school to 300 e-mails a day, and the sender address must be verified in Brevo (a Gmail sender may be sent to spam; a school domain is better later). Setup: [apps/api/docs/deploy.md](../../apps/api/docs/deploy.md).
- Reading the sessions table needs a database privilege the API's user may not have in production; if ending sessions fails it is only logged and the password still changes.
- Supabase's own reset e-mail and the `passwordRecovery` redirect are no longer used for this; the invite code still goes through them.
- Refines [ADR 0043](0043-password-reset.md).
