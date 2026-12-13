# Edge Functions and teacher invites

**The app no longer calls the two Edge Functions**: since [ADR 0049](adr/0049-invites-and-daily-summary-in-the-api.md) the API does both
(`POST /teachers/{id}/invite` and the push endpoints). They stay deployed, with their SQL functions, only until the new app is in
production; a follow-up removes them. Until then this page describes the same flow, now in the API's `teachers/` package.

An Edge Function is a small piece of server code that runs on Supabase. This page is about
[`invite-teacher`](../supabase/functions/invite-teacher/index.ts), which creates a teacher's login and returns an invite code
that the owner sends by WhatsApp ([ADR 0015](adr/0015-teacher-logins-by-invite.md)). It needs Supabase's secret key,
which must never be in the app. No e-mail is sent, so Supabase needs no e-mail (SMTP) setup.
The other function, `push-notifications`, sends the owner's daily summary ([notifications.md](notifications.md)).

## How an invite works

1. The owner opens **Professores**, taps the teacher (or **Novo professor**), fills **Celular / WhatsApp** and saves.
   Teachers log in with that phone. Supabase logins need an e-mail, so the app turns the phone into one that is never mailed
   (`5584999990000@tel.invalid`, `apps/mobile/lib/domain/phone.dart`). Gildo's owner login is an e-mail; the school owner's is his phone (ADR 0031),
   so don't invite a teacher with the school owner's phone.
2. The API checks that the caller is an administrator of the teacher's school, using the role
   picked in the app (the `X-Role` header, ADR 0042), and that the
   phone isn't another teacher's; then it creates the login, links it to the teacher and returns a one-time code. The list
   shows "Convite pendente".
3. The app shows **Convite pronto**: **Enviar pelo WhatsApp** opens a chat with the phone on the teacher's form and a ready
   message with the steps and the code; **Copiar mensagem** copies it to paste anywhere
   (the only option when the form has no phone).
4. The teacher installs the app ([apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md)), taps **Recebi um convite** on the login screen,
   types the phone and the code, and creates a password.
5. From then on the teacher logs in with phone and password (field **E-mail ou celular**), and the list shows "Com login no app".

It is a code and not a link because WhatsApp opens links to show a preview, which would use up a one-time link
before the teacher taps it.

The code logs the teacher in once, like a temporary password, so send it only to them. It is not saved anywhere;
if it expired or got lost, open the teacher and tap **Gerar novo convite** (this also works if the teacher used the code
but never created the password). If the phone was mistyped, correct it and save: the new phone gets a code and the old, unaccepted login is deleted.
Changing the phone of a teacher who already logs in keeps their login and password, now with the new number.

**Forgotten password.** A teacher (or an administrator who logs in with a phone and is linked to a teacher) who forgot
the password asks an administrator, who opens the teacher and taps **Gerar código para nova senha**. The function, called
with `reset: true` for the teacher's current phone login, marks the login as needing a password (`needs_password`) and
returns a one-time recovery code, sent the same way as an invite. The teacher taps **Recebi um convite**, types the phone
and the code, and creates a new password. Phone logins have no e-mail or SMS, so this is the free way to reset them; an
administrator can therefore reset the password of anyone linked to a teacher in their school, like they can invite them
(ADR 0043). The old password works until the new one is saved, but the app asks for a new one right away, and the list
shows "Convite pendente" until then. Teachers with a real e-mail login don't get the button.

A teacher who already logs in with a real e-mail (made in the dashboard before this change) keeps it.

## How it reaches Supabase

The `functions` job of [.github/workflows/deploy.yml](../.github/workflows/deploy.yml) deploys every function in
`supabase/functions/` when a change to that folder is merged into `main`. [.github/workflows/supabase-functions.yml](../.github/workflows/supabase-functions.yml)
runs `deno lint` and `deno check` on pull requests. You can also start the deploy by hand:
**Actions > Deploy > Run workflow**, target `functions`.
Per-function settings, such as `verify_jwt`, are in `supabase/config.toml`; a change to that file alone doesn't start
the workflow, so run it by hand afterwards.
The job waits for the migrations of the same merge, so a function never goes live before the migration it needs.

## One-time setup

Do these once, in the Supabase dashboard and on GitHub, before inviting the first teacher (step 2 right away).
Menu names may move a little as Supabase updates its dashboard.

### 1. Let the GitHub token deploy functions

The workflow reuses the `SUPABASE_ACCESS_TOKEN` secret from [migrations.md](migrations.md#1-create-the-two-secrets).
If its first run fails at the **deploy** step with a permission error, generate a new token at
https://supabase.com/dashboard/account/tokens that can also write Edge Functions (or has full access),
and replace the secret's value on GitHub.

### 2. Sign-up (ADR 0045)

Since the school sign-up (issue #79) the app has a sign-up screen. **Authentication > Sign In / Providers > Allow new
users to sign up** must be **on**, with **Confirm email** on, so nobody registers an address that isn't theirs before
an invite. A login with no school sees no data. Supabase's built-in e-mail only reaches the project's team (ADR 0043):
set up an own SMTP before outside schools sign up. Invites keep working.

### 3. Code lifetime and length

**Authentication > Sign In / Providers > Email** (menu names vary a little):
- **Email OTP Expiration**: `86400` (24 hours, the maximum). It is how long an invite code works; the default 1 hour is
  too short for a teacher who reads messages later.
- **Email OTP Length** (optional, recommended): `8`, so a code is much harder to guess than the default 6 digits.
  The app accepts either.

Save. The redirect URL `educacaomusical://convite` added earlier is no longer used; it can stay or be removed.

### 4. Merge and install the new APK

After this branch is merged, check **Actions > Supabase Edge Functions**: both jobs should be green.
Then build a new APK and install it ([apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md)): only an app built from this change has
**Recebi um convite**. Uninstall the old app first ([apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md#updating)). Teachers need this new APK too.
The migration that comes with it (`0007_teacher_invites.sql`) is applied by the migrations workflow at the same time.
Then invite yourself as a test teacher, with your own phone number (your owner login is your e-mail, so they don't clash; not the school owner's phone, which is his login), to try the whole flow.

## If something fails

- The app says "Não foi possível criar o convite": open Supabase > **Edge Functions > invite-teacher > Logs**
  and copy the latest error into the chat.
- The teacher sees "Código inválido ou vencido": check that they typed the same phone as on their form; otherwise
  tap **Gerar novo convite** and send the new code (each new code replaces the old one).
