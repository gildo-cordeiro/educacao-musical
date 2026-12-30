# Production

The app has one Supabase project, and it is production: the one in the workflows
(project ref `kmizehceqtuzggcfmyfv`). Why only one: [ADR 0026](adr/0026-one-supabase-project-with-weekly-backups.md).

| What | How | Doc |
|------|-----|-----|
| Database changes | Merged migrations are applied by GitHub Actions | [migrations.md](migrations.md) |
| Edge Functions | Deployed by GitHub Actions on merge | [edge-functions.md](edge-functions.md) |
| App | APK built by GitHub Actions, installed from the `latest` release | [apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md) |
| Web app (iPhone) | Published to Cloudflare Pages by GitHub Actions on merge | [apps/mobile/docs/web-app.md](../apps/mobile/docs/web-app.md) |
| API | Deployed to Google Cloud Run (São Paulo) by GitHub Actions on merge, once Google Cloud is set up | [apps/api/docs/deploy.md](../apps/api/docs/deploy.md) |
| Backups | Weekly dump by GitHub Actions | [below](#backups) |

## Before the school starts using it

1. **Owner logins.** There are two owners (ADR 0031). The first login ever created (Gildo's, by e-mail) is one.
   The school owner logs in with his phone: create his login in **Authentication > Users > Add user > Create new user**
   with the e-mail `<digits>@tel.invalid`, where `<digits>` is 55, the area code and the phone as he types it
   (`apps/mobile/lib/domain/phone.dart`), a password, and **Auto Confirm User** ticked. Create it **before merging** migration
   `0020_school_owner_login.sql`, which makes that login an owner and fails if it isn't there.
   He sets his name in the app (**Informe seu nome**). His password can't be reset by e-mail: if his login is linked to a
   teacher, another administrator can give him a code (**Gerar código para nova senha**, [edge-functions.md](edge-functions.md));
   otherwise change it in the same dashboard screen.
   Gildo also teaches: migration `0025_gildo_teaches_with_email_login.sql` moved his teacher row (`gildo`) from his old
   phone login, (84) 99104-4155, to his e-mail login, which is then administrator and teacher and picks the role after
   signing in (**Trocar perfil**, ADR 0042). The phone login's teacher role is ended, not deleted (ADR 0041), so that login
   gets nothing in the app.
2. **Password reset e-mail.** **Esqueci a senha** for an e-mail login (Gildo's) works only in the web app: it e-mails a
   link that opens the web app, which then asks for the new password (ADR 0043). In the dashboard,
   **Authentication > URL Configuration**, set **Site URL** to the web app's address
   ([web-app.md](../apps/mobile/docs/web-app.md)) and add it under **Redirect URLs**, or the link opens `localhost`. To try
   it with `flutter run -d chrome`, also add `http://localhost:*`. Supabase's built-in e-mail sends only to members of the
   Supabase project's team and at most 2 e-mails an hour, which is enough for Gildo's own login.
3. **Test data.** Records created while testing (students, plans, teachers) go to the same database the school will use.
   Delete them in the app before handing it over (the bin icon on each edit screen, students on their profile; ADR 0032).
   Records with a paid fee or marked attendance can't be deleted: ask in the chat and they will be cleared with a migration.
4. **Signing key.** Set it up before installing the app on the owner's and teachers' phones, so updates install
   on top ([apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md#one-time-setup-the-signing-key)).
5. **Secrets.** Make sure the migration secrets exist ([migrations.md](migrations.md#1-create-the-two-secrets)) and create the backup key ([below](#one-time-setup-of-the-key)): the backup uses both.

## Free plan limits that matter

- **Pausing**: a free project with no activity for 7 days is paused. Daily use of the app is enough to avoid it.
  A paused project is resumed in the dashboard (**Resume project**); data is kept.
- **No backups**: Supabase only backs up paid plans. The workflow below makes our own.

## Backups

[.github/workflows/supabase-backup.yml](../.github/workflows/supabase-backup.yml) runs every Monday at
03:00 (Brasília time), and can be started by hand: **Actions > Supabase backup > Run workflow**.
It uses the migration secrets and the Variable `BACKUP_AGE_PUBLIC_KEY` ([below](#one-time-setup-of-the-key)).

The repository is public, so anyone with a GitHub account can download its artifacts. The backup is therefore
encrypted with [age](https://github.com/FiloSottile/age) before it is uploaded, the same way the Spendly repository does it
([ADR 0053](adr/0053-encrypted-backups-in-a-public-repository.md)). Each run saves an artifact named
`supabase-backup-<number>`, kept for 90 days. It holds one file, `backup.tar.gz.age`, with `roles.sql`, `schema.sql`
and `data.sql` inside (the content of the tables the Supabase CLI dumps).

### One-time setup of the key

1. On your computer, install age (`brew install age`, `apt install age` or `winget install FiloSottile.age`) and run
   `age-keygen -o backup-key.txt`. It prints `Public key: age1...`.
2. On GitHub, in **Settings > Secrets and variables > Actions > Variables**, create `BACKUP_AGE_PUBLIC_KEY` with that
   `age1...` line. It is the public half: it can only encrypt, so it is a Variable, not a secret.
3. Keep `backup-key.txt` (the private half) somewhere safe outside the repository, such as the project's Drive and a
   password manager. Without it a backup cannot be opened; with it, anyone can read every backup. Never paste it in a
   chat or a file in the repository.
4. Run **Actions > Supabase backup > Run workflow** once and check that it is green and that the artifact appeared.
5. Delete the older `supabase-backup-*` artifacts from before the encryption: they are plain text.

- To download one: **Actions > Supabase backup >** a green run **> Artifacts**. Unzip the download, then open the file
  with `age -d -i backup-key.txt backup.tar.gz.age | tar -xzf -`, which creates a `backup/` folder.
- The files hold personal data (names, phones, password hashes). Open them only to restore, and don't share them.
- If a run fails, GitHub e-mails you (if notifications are on); the failed step says which secret is missing.
- The artifacts count toward the GitHub Actions storage quota of the free plan. Fine while the database is small;
  if it grows to hundreds of MB, ask in the chat to keep them for less time.
- Before a risky migration, start a backup by hand first.

### Restoring

Restoring overwrites data, so ask in the chat first. The usual way is loading the three files into a new
Supabase project with `psql` (after opening the backup as above), as in [Supabase's guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore).
