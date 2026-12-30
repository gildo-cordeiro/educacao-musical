# 0013. Migrations are applied by GitHub Actions

- Status: Accepted
- Supersedes: the part of ADR 0003 about running migrations by hand
- Date: 2026-12-06

## Context

Migrations were run by hand in the Supabase SQL Editor. It is easy to skip one, run one twice,
or lose track of which ones the database has. The app can't apply them itself: it only has the
publishable key, which must not be able to change the schema.

## Decision

- A GitHub Actions workflow applies migrations with the Supabase CLI (`supabase db push`)
  on every merge into `main` that changes `supabase/migrations/`, after the database tests pass.
- Supabase records applied migrations in `supabase_migrations.schema_migrations`;
  on the first run, the workflow detects migrations already run by hand and records them with
  `supabase migration repair`.
- The CLI needs a personal access token and the database password, kept as GitHub secrets.
  The project ref is not secret (it is part of the app's URL) and lives in the workflow.
- For now there is a single Supabase project, `kmizehceqtuzggcfmyfv` (moved to `ltdtyperrzwnnmjzcldg` by [ADR 0058](0058-database-moved-to-sao-paulo.md)). Migrations are tested on a
  throwaway PostgreSQL in the workflow instead of a second Supabase project.
- Files keep the four-digit numbering (`0007_name.sql`); the CLI accepts any number as the version.

How to set it up and use it: [docs/migrations.md](../migrations.md).

## Consequences

- Merging is deploying: a migration on `main` reaches the real database within minutes.
  Review migrations before merging.
- The SQL Editor is for reading data and one-off fixes, not for schema changes.
- A separate test project can be added later by running the same workflow against another project ref.
