# Production

The app has one Supabase project, and it is production: the one in the workflows
(project ref `kmizehceqtuzggcfmyfv`). Why only one: [ADR 0026](adr/0026-one-supabase-project-with-weekly-backups.md).

| What | How | Doc |
|------|-----|-----|
| Database changes | Merged migrations are applied by GitHub Actions | [migrations.md](migrations.md) |
| Edge Functions | Deployed by GitHub Actions on merge | [edge-functions.md](edge-functions.md) |
| App | APK built by GitHub Actions, installed from the `latest` release | [android-apk.md](android-apk.md) |
| Web app (iPhone) | Published to Cloudflare Pages by GitHub Actions on merge | [web-app.md](web-app.md) |
| Backups | Weekly dump by GitHub Actions | [below](#backups) |

## Before the school starts using it

1. **Owner login.** The first login ever created becomes the owner; every later one becomes a teacher
   (`supabase/migrations/0001_initial_schema.sql`). Check in **Authentication > Users** which login was
   created first. If it is the school owner's, nothing to do. If it is yours, ask in the chat before
   creating the owner's login: there is no screen to hand the owner role to someone else yet.
   To create it: **Authentication > Users > Add user > Create new user**, with the owner's e-mail and a password,
   and tick **Auto Confirm User**.
2. **Test data.** Records created while testing (students, plans, teachers) go to the same database the school will use.
   The app has no delete button for them yet: ask in the chat before handing it over, and they will be cleared with a migration.
3. **Signing key.** Set it up before installing the app on the owner's and teachers' phones, so updates install
   on top ([android-apk.md](android-apk.md#one-time-setup-the-signing-key)).
4. **Secrets.** Make sure the migration secrets exist ([migrations.md](migrations.md#1-create-the-two-secrets)): the backup uses them too.

## Free plan limits that matter

- **Pausing**: a free project with no activity for 7 days is paused. Daily use of the app is enough to avoid it.
  A paused project is resumed in the dashboard (**Resume project**); data is kept.
- **No backups**: Supabase only backs up paid plans. The workflow below makes our own.

## Backups

[.github/workflows/supabase-backup.yml](../.github/workflows/supabase-backup.yml) runs every Monday at
03:00 (Brasília time), and can be started by hand: **Actions > Supabase backup > Run workflow**.
It needs no setup of its own: it uses the migration secrets.

Each run saves three files as an artifact named `supabase-backup-<number>`, kept for 90 days:
`roles.sql`, `schema.sql` and `data.sql` (the content of every table, including logins).

- To download one: **Actions > Supabase backup >** a green run **> Artifacts**.
- The files hold personal data (names, phones, password hashes). Download them only to restore,
  and don't share them.
- If a run fails, GitHub e-mails you (if notifications are on); the failed step says which secret is missing.
- The artifacts count toward the GitHub Actions storage quota of the free plan. Fine while the database is small;
  if it grows to hundreds of MB, ask in the chat to keep them for less time.
- Before a risky migration, start a backup by hand first.

### Restoring

Restoring overwrites data, so ask in the chat first. The usual way is loading the three files into a new
Supabase project with `psql`, as in [Supabase's guide](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore).
