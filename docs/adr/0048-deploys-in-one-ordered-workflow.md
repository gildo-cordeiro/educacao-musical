# 0048. Deploys to production run in one workflow, in order

- Status: Accepted
- Date: 2026-12-13

## Context

Issue #125. On every merge into `main`, four workflows started at the same time: migrations (ADR 0013), Edge Functions
(ADR 0015), the API (ADR 0036) and the web app (ADR 0029). A merge that brought a migration together with an API or app
change could put the new code online before the database had the tables it needs. The API and web workflows also kept
a job that only waited for the one-time setup (secrets, Cloudflare project), already done.

## Decision

- One workflow, `.github/workflows/deploy.yml`, replaces `supabase-migrations.yml`, `api-deploy.yml`, `web-app.yml` and the
  deploy job of `supabase-functions.yml`. Order: database tests, then migrations, then the API (until the new revision receives traffic), then the web app and the Edge Functions in parallel. The app and the functions depend on the API, so they wait for it; if only they changed, they run straight away.
- Each part runs only if its files changed since the last successful run of the workflow (`git diff`, no third-party action).
  Comparing with the last success, not with the previous commit, means a part whose run failed, or whose run was
  replaced by a newer one while waiting, is tried again on the next merge. The first run, with nothing to compare, deploys everything.
- A part that is skipped doesn't block the next ones; a failed migration or API deploy stops everything after it.
- Runs wait for each other (`concurrency` without cancelling), so two revisions or two `db push` never run together.
- Started by hand, the workflow takes a target (`all`, `migrations`, `functions`, `api` or `web`).
- The checks stay on pull requests (`ci.yml`, `api.yml`, `supabase-functions.yml`). The deploy doesn't repeat the Flutter
  and API tests, which would cost minutes on every merge; the database tests are repeated because they are the lock before `db push`.
- `android-apk.yml` no longer runs `flutter analyze` and `flutter test`: the pull request already did.

## Consequences

- A function, API or app that needs a new migration never goes live before it.
- Fewer runs and virtual machines per merge, and one place to read what went to production.
- Nothing forces the pull request checks to pass before merging: that needs branch protection with required checks,
  a GitHub setting that isn't in the repository.
- One run now holds the lock for the whole deploy (the API takes the longest), so a second merge waits for it, and the web app goes live only after the API, which makes a merge with both take longer.
