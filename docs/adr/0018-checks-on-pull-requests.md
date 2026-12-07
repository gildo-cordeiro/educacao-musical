# 0018. Checks run on pull requests

- Status: Proposed
- Date: 2026-12-07

## Context

Analysis and tests only ran inside the manual APK workflow (ADR 0014) and before deploying migrations,
so a pull request could break them unnoticed (issue #20). GitHub Actions minutes are limited (private repository).

## Decision

A **Checks** workflow (`.github/workflows/ci.yml`) runs on pull requests into `main`, in two jobs:
`flutter analyze` with `flutter test`, and the database tests (`supabase/tests/run.sh`) on a throwaway PostgreSQL.
It runs only when app, test, asset, dependency or migration files change; docs-only pull requests skip it.
It can also be started by hand. It doesn't run on pushes to branches without a pull request.

## Consequences

- A pull request shows whether it breaks analysis or tests before merging.
- Each run costs a few minutes; a new push to the same pull request cancels the older run.
- The APK and migration workflows keep their own checks, so they still stop on a broken commit.
- Pull requests that skip it report no **Checks** status, so it can't be made a required check in branch protection
  as it is. Edge Function changes (`supabase/functions/`) are not checked here.
