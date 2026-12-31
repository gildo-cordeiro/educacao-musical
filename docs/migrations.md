# Database migrations

Migrations (the numbered files in `supabase/migrations/`) are applied to Supabase by GitHub Actions,
not by hand. They run in the `database-tests` and `migrations` jobs of [.github/workflows/deploy.yml](../.github/workflows/deploy.yml),
which runs them before anything else it deploys ([ADR 0048](adr/0048-deploys-in-one-ordered-workflow.md)).
The decision to apply them from GitHub Actions is in [ADR 0013](adr/0013-migrations-applied-by-github-actions.md).

## How it works

Every merge into `main` that changes `supabase/migrations/` (or the database tests) starts the workflow:

1. **database-tests**: runs the database tests (`supabase/tests/run.sh`) on a throwaway PostgreSQL.
   If they fail, nothing touches Supabase.
2. **migrations**: the Supabase CLI connects to the project and runs `supabase db push`,
   which applies only the migrations not applied yet. Supabase keeps the list of applied ones
   in the table `supabase_migrations.schema_migrations`.

Each migration runs in a transaction: if one fails, its changes are undone and the later ones are not run.
The run shows up red in the repository's **Actions** tab, and GitHub e-mails whoever merged (if notifications are on).

The Edge Functions, the API and the web app of the same merge start only after this finishes, and not at all if it fails.
You can also start it by hand: **Actions > Deploy > Run workflow**, target `migrations` (from `main` only).

## One-time setup

Do this once, right after this workflow is merged into `main` (the **Run workflow** button only
appears then), and before merging any new migration. If a migration is merged first, the run fails
without changing anything; finish this setup and run it again.

### 1. Create the two secrets

The workflow needs two secrets. You create them on GitHub yourself; never paste them in a chat or a file.
The weekly backup ([production.md](production.md#backups)) uses the same two, plus its own encryption key, the Variable `BACKUP_AGE_PUBLIC_KEY`
([production.md](production.md#one-time-setup-of-the-key)): if you reset
the database password, update `SUPABASE_DB_PASSWORD` too.

**Supabase access token**

1. Open https://supabase.com/dashboard/account/tokens and click **Generate new token**.
2. Name: `github-actions`. If it offers to limit access, pick this project with **Read** on
   *Project Settings*, *API Keys* and *API Key Secrets* (what Supabase's docs ask for).
   If the first run then fails at the **link** step with an access or "network is unreachable" error,
   create a token with full access and replace the secret.
3. Copy the token (it is shown only once).
4. On GitHub, open the repository > **Settings > Secrets and variables > Actions > New repository secret**.
   Name `SUPABASE_ACCESS_TOKEN`, paste the token, **Add secret**.

**Database password**

1. Use the database password saved when the project was created.
   Forgot it? In Supabase: **Project Settings > Database > Reset database password**.
   This does not affect the app, which uses the publishable key, not this password.
2. On GitHub, add another secret: name `SUPABASE_DB_PASSWORD`, paste the password, **Add secret**.

### 2. Run the workflow once

On GitHub: **Actions > Supabase migrations > Run workflow > Run workflow**. There is nothing to fill in.

Migrations used to be run by hand in the SQL Editor, so at first Supabase has no record of them.
On that first run the workflow finds which ones are already in the database
([supabase/scripts/applied_by_hand.sql](../supabase/scripts/applied_by_hand.sql), read-only),
records them as applied (`supabase/scripts/mark_applied_by_hand.sh`), and pushes the rest.
On later runs the **Mark migrations run by hand as applied** step finds the history and does nothing. Open the run and check the last **migration list** step:
every version should have a value in both the *Local* and *Remote* columns.
If that step cannot read the history (wrong database password, network restriction), it fails with the CLI's error code and message instead of marking anything.

If the migrations found are not the first ones in order (for example 0001 and 0003 but not 0002),
the run stops at that step with "Migrations found in the database (...) are not the first ones in order",
before changing anything; ask in the chat.

If the run is red, open the failed step, copy the error and ask in the chat. The failing migration was
undone; the ones before it stay applied.
If `0020_school_owner_login.sql` fails with "Login of the school owner ... not found", create his login first
([production.md](production.md#before-the-school-starts-using-it)), then run the workflow again by hand.
If `0025_gildo_teaches_with_email_login.sql` fails with "Professor ligado ao login de celular ... não encontrado", no teacher
is linked to the login `5584991044155@tel.invalid`, or Gildo's e-mail login is missing. Don't change it by hand; ask in the chat.

## Adding a migration

1. Create the next numbered file, for example `supabase/migrations/0007_short_name.sql`.
   Keep the four-digit numbering; don't use `supabase migration new`, which names files by timestamp.
2. Add a test in `supabase/tests/` and run them locally (see [apps/mobile/docs/how-to-run.md](../apps/mobile/docs/how-to-run.md#5-tests)).
3. Merge into `main`. The workflow applies it.

Never edit a migration that has already run: Supabase will not run it again, so the change would
never reach the database. Write a new migration instead.

## Backups

A GitHub Actions workflow backs up the database every week; before a risky migration, start one by hand
([production.md](production.md#backups)).
