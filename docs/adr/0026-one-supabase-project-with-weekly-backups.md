# 0026. One Supabase project, with weekly backups by GitHub Actions

- Status: Proposed
- Date: 2026-12-07

## Context

Issue #21 asks for separate test and production Supabase projects, or a documented decision to use one.
The free plan allows two projects, pauses one after 7 days without activity, and has no backups.
The database rules are already tested on a throwaway PostgreSQL (`supabase/tests/`, ADR 0025).

## Decision

- Use the one existing project as production. There is no separate test project.
- Try changes on Chrome or a phone against that project with your own test logins, and clear test data before the
  school starts using the app ([docs/production.md](../production.md)).
- A GitHub Actions workflow dumps roles, schema and data every week (and on demand) with `supabase db dump`,
  kept as a run artifact for 90 days. It reuses the migration secrets.

## Consequences

- One set of secrets, one URL in the app, nothing to keep in sync between two projects.
- Testing in the app touches real data once the school uses it. If that becomes a problem, a second free project
  can be added later (it would pause when unused, and need its own URL and secrets).
- Backups exist without a paid plan, but up to a week of data can be lost, and restoring is by hand.
- The artifacts hold personal data. While the repository was private they were visible only to people with access to it; since it became public they are encrypted (ADR 0053).
