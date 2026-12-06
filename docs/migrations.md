# Database migrations

Migrations (the numbered files in `supabase/migrations/`) are applied to Supabase by GitHub Actions,
not by hand. The workflow is [.github/workflows/supabase-migrations.yml](../.github/workflows/supabase-migrations.yml)
and the decision is in [ADR 0012](adr/0012-migrations-applied-by-github-actions.md).

## How it works

Every merge into `main` that changes `supabase/migrations/` starts the workflow:

1. **test**: runs the database tests (`supabase/tests/run.sh`) on a throwaway PostgreSQL.
   If they fail, nothing touches Supabase.
2. **deploy**: the Supabase CLI connects to the project and runs `supabase db push`,
   which applies only the migrations not applied yet. Supabase keeps the list of applied ones
   in the table `supabase_migrations.schema_migrations`.

Each migration runs in a transaction: if one fails, its changes are undone and the later ones are not run.
The run shows up red in the repository's **Actions** tab, and GitHub e-mails whoever merged (if notifications are on).

You can also start it by hand: **Actions > Supabase migrations > Run workflow** (from `main` only;
runs from other branches only test).

## One-time setup

Do this once, right after this workflow is merged into `main` (the **Run workflow** button only
appears then), and before merging any new migration. If a migration is merged first, the run fails
without changing anything; finish this setup and run it again.

### 1. Create the two secrets

The workflow needs two secrets. You create them on GitHub yourself; never paste them in a chat or a file.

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

### 2. Tell Supabase which migrations already ran

Until now migrations were run by hand in the SQL Editor, so Supabase has no record of them.
Without this step the first push would try to run `0001` again and fail.

1. In Supabase, open **SQL Editor > New query**, paste
   [supabase/scripts/applied_by_hand.sql](../supabase/scripts/applied_by_hand.sql) and click **Run**.
   It lists each migration with `applied` true or false. The `true` ones should come first, with no gaps
   (for example 0001 to 0004 true, 0005 and 0006 false). If not, ask in the chat before going on.
2. On GitHub: **Actions > Supabase migrations > Run workflow**. In **mark_applied**, type the versions
   that came out `true`, separated by spaces (for example `0001 0002 0003 0004`), and click **Run workflow**.
3. The workflow marks those as applied, then pushes the ones still missing.
   Open the run and check the last **migration list** step: every version should have
   a value in both the *Local* and *Remote* columns.

Type only versions that came out `true`: a marked version is never run again.
After this first run, leave **mark_applied** empty.

If the run is red, open the failed step, copy the error and ask in the chat. The failing migration was
undone; the ones before it stay applied.

## Adding a migration

1. Create the next numbered file, for example `supabase/migrations/0007_short_name.sql`.
   Keep the four-digit numbering; don't use `supabase migration new`, which names files by timestamp.
2. Add a test in `supabase/tests/` and run them locally (see [how-to-run.md](how-to-run.md#5-tests)).
3. Merge into `main`. The workflow applies it.

Never edit a migration that has already run: Supabase will not run it again, so the change would
never reach the database. Write a new migration instead.

## Backups

Before a risky migration, check **Database > Backups** in the Supabase dashboard to see which
backups your plan keeps. If there is none recent, copy the important tables out first
(Table Editor > the table > **Export to CSV**).
