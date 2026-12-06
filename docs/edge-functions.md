# Edge Functions and teacher invites

An Edge Function is a small piece of server code that runs on Supabase. The app has one,
[`invite-teacher`](../supabase/functions/invite-teacher/index.ts), which creates a teacher's login and e-mails
them an invite ([ADR 0015](adr/0015-teacher-logins-by-invite.md)). It needs Supabase's secret key, which must never be in the app.

## How an invite works

1. The owner opens **Professores**, taps the teacher (or **Novo professor**), fills **E-mail para entrar no app** and saves.
2. The function checks in the database that the caller is the owner and the e-mail isn't another teacher's,
   creates the login and links it to the teacher. The list shows "(convite pendente)" next to the e-mail.
3. The teacher gets an e-mail. **They need the app installed on their Android phone first**
   ([android-apk.md](android-apk.md)). Tapping the link on that phone opens the app, which asks them to create a password.
   The link does nothing on a computer.
4. From then on the teacher logs in with e-mail and password, and the list shows only the e-mail.

If the link expired or got lost, open the teacher and tap **Reenviar convite**. If the teacher opened the link but
never created the password, resending sends a login link instead (the *Reset password* e-mail), which leads to the
same password screen. If the e-mail was mistyped,
correct it and save: the new address gets the invite and the old, unaccepted one is deleted.
If the e-mail already has a login (for example the owner, who also teaches), it is linked without sending an e-mail.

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
set `86400` (24 hours, the maximum) and save. The default is 1 hour, too short for a teacher who reads e-mail later.

### 5. Send e-mails from your own account (SMTP)

Supabase's built-in e-mail only delivers to members of your Supabase team, at most 2 per hour,
so teachers would never get the invite. Use a Gmail account instead (preferably the school's), or Brevo (below):

1. In that Google account, turn on **2-Step Verification**, then create an app password at
   https://myaccount.google.com/apppasswords (name it `supabase`). Copy the 16 letters.
2. In Supabase: **Authentication > Emails > SMTP Settings**, turn on **Enable custom SMTP** and fill in:
   - Sender email: the Gmail address. Sender name: `Educação Musical`.
   - Host `smtp.gmail.com`, port `465`, username: the Gmail address, password: the app password.
3. Save. Then **Authentication > Rate Limits**: raise **emails per hour** to `30`, which is enough.

Brevo (free plan, what the school uses) works too: in Brevo, **SMTP & API > SMTP**, generate an SMTP key; in Supabase use
host `smtp-relay.brevo.com`, port `587`, the SMTP login Brevo shows as username and the key as password.
The sender e-mail must be one verified in Brevo.

### 6. Write the e-mails in Portuguese

**Authentication > Emails > Templates > Invite user**:

- Subject: `Seu acesso ao app da Educação Musical`
- Body:

  ```html
  <h2>Olá!</h2>
  <p>Você foi convidado para usar o app da escola Educação Musical.</p>
  <p>Com o app já instalado no seu celular Android, abra este e-mail no celular e toque no link abaixo para criar sua senha:</p>
  <p><a href="{{ .ConfirmationURL }}">Criar minha senha</a></p>
  <p>O link vale por 24 horas. Se ele expirar, peça um novo convite à escola.</p>
  ```

Also **Templates > Reset password** (sent when a teacher opened the invite but didn't create the password):

- Subject: `Crie sua senha do app da Educação Musical`
- Body:

  ```html
  <p>Abra este e-mail no celular onde o app está instalado e toque no link para criar sua senha:</p>
  <p><a href="{{ .ConfirmationURL }}">Criar minha senha</a></p>
  ```

### 7. Merge and install the new APK

After this branch is merged, check **Actions > Supabase Edge Functions**: both jobs should be green.
Then build a new APK and install it ([android-apk.md](android-apk.md)): only an app built from this change opens the
invite link. Uninstall the old app first ([android-apk.md](android-apk.md#updating)). Teachers need this new APK too.
The migration that comes with it (`0007_teacher_invites.sql`) is applied by the migrations workflow at the same time.
Then invite yourself with another e-mail address to try the whole flow on your phone.

## If something fails

- The app says "Não foi possível enviar o convite": open Supabase > **Edge Functions > invite-teacher > Logs**
  and copy the latest error into the chat. A common cause is the SMTP settings in step 5.
- The app says "Não foi possível enviar o e-mail do convite": Supabase couldn't send through SMTP. Open
  **Logs & Analytics > Auth** for the reason, and check the SMTP settings in step 5 (username, key, verified sender).
- The app opens on the login screen saying the link expired or was already used: tap **Reenviar convite**.
  Some e-mail apps open links by themselves to check them, which uses up the link; if it keeps happening, ask in the chat.
- The link opens the browser and nothing happens: the app isn't installed (or is an older APK), or step 3 was skipped.
