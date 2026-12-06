# Edge Functions and teacher invites

An Edge Function is a small piece of server code that runs on Supabase. The app has one,
[`invite-teacher`](../supabase/functions/invite-teacher/index.ts), which creates a teacher's login and returns an invite link
that the owner sends by WhatsApp ([ADR 0015](adr/0015-teacher-logins-by-invite.md)). It needs Supabase's secret key,
which must never be in the app. No e-mail is sent, so Supabase needs no e-mail (SMTP) setup.

## How an invite works

1. The owner opens **Professores**, taps the teacher (or **Novo professor**), fills **E-mail para entrar no app** and saves.
   The e-mail is only the teacher's login name; nothing is sent to it.
2. The function checks in the database that the caller is the owner and the e-mail isn't another teacher's,
   creates the login, links it to the teacher and returns a one-time link. The list shows "(convite pendente)" next to the e-mail.
3. The app shows **Convite pronto**: **Enviar pelo WhatsApp** opens a chat with the phone on the teacher's form and a ready
   message with the link; **Copiar mensagem** copies it to paste anywhere (the only option when the form has no phone).
4. **The teacher needs the app installed on their Android phone first** ([android-apk.md](android-apk.md)).
   Tapping the link on that phone opens the app, which asks them to create a password. The link does nothing on a computer.
5. From then on the teacher logs in with e-mail and password, and the list shows only the e-mail.

The link logs the teacher in once, like a temporary password, so send it only to them. It is not saved anywhere;
if it expired or got lost, open the teacher and tap **Gerar novo convite** (this also works if the teacher opened the link
but never created the password). If the e-mail was mistyped, correct it and save: the new address gets a link and the old,
unaccepted login is deleted. If the e-mail already has a login with a password (for example the owner, who also teaches),
it is linked and no link is shown.

## How it reaches Supabase

The workflow [.github/workflows/supabase-functions.yml](../.github/workflows/supabase-functions.yml) deploys every function in
`supabase/functions/` when a change to that folder is merged into `main`, after `deno lint` and `deno check` pass.
On pull requests, and when started by hand from another branch, it only runs the checks. You can also start it by hand:
**Actions > Supabase Edge Functions > Run workflow**.
It runs separately from the migrations workflow, so on the merge that adds both, the function can go live a minute
before its migration and fail in the meantime; just wait for both runs to finish.

## One-time setup

Do these once, in the Supabase dashboard and on GitHub, before inviting the first teacher (step 2 right away).
Menu names may move a little as Supabase updates its dashboard.

### 1. Let the GitHub token deploy functions

The workflow reuses the `SUPABASE_ACCESS_TOKEN` secret from [migrations.md](migrations.md#1-create-the-two-secrets).
If its first run fails at the **deploy** step with a permission error, generate a new token at
https://supabase.com/dashboard/account/tokens that can also write Edge Functions (or has full access),
and replace the secret's value on GitHub.

### 2. Turn off public sign-up (important)

**Authentication > Sign In / Providers > Allow new users to sign up**: turn it **off** and save.
The app has no sign-up screen, but Supabase would still accept a sign-up from anyone who knows the project's address,
and someone could create a login with a teacher's e-mail before the invite. Invites keep working with this off.

### 3. Allow the app's link

**Authentication > URL Configuration > Redirect URLs > Add URL**, add `educacaomusical://convite`, save.
Without it, the invite link opens Supabase's default site instead of the app.

### 4. Give the link more time

**Authentication > Providers > Email > Email OTP Expiration** (or **Authentication > Sign In / Providers**):
set `86400` (24 hours, the maximum) and save. It is how long an invite link works; the default 1 hour is too short for a teacher who reads messages later.

### 5. Merge and install the new APK

After this branch is merged, check **Actions > Supabase Edge Functions**: both jobs should be green.
Then build a new APK and install it ([android-apk.md](android-apk.md)): only an app built from this change opens the
invite link. Uninstall the old app first ([android-apk.md](android-apk.md#updating)). Teachers need this new APK too.
The migration that comes with it (`0007_teacher_invites.sql`) is applied by the migrations workflow at the same time.
Then invite yourself as a test teacher, with another e-mail address and your own phone, to try the whole flow.

## If something fails

- The app says "Não foi possível criar o convite": open Supabase > **Edge Functions > invite-teacher > Logs**
  and copy the latest error into the chat.
- The app opens on the login screen saying the link expired or was already used: tap **Gerar novo convite** and send the new link.
  Some apps open links by themselves to preview them, which can use up the link; if it keeps happening, ask in the chat.
- The link opens the browser and nothing happens: the app isn't installed (or is an older APK), or step 3 was skipped.
