# 0058. The database moved to São Paulo

- Status: Accepted
- Date: 2026-12-30

## Context

The Supabase project (database and login) was in us-west-2 while the API runs on Cloud Run in southamerica-east1. A query takes under 11 ms inside the database, but every round trip between São Paulo and Oregon costs around 200 ms, and a request needs about four of them ([ADR 0056](0056-faster-and-smoother-site.md)). That distance, not the database, was most of the time the screens took to load.

The Free plan allows two active projects per owner and both were taken (this one and Spendly's), so a third project in São Paulo was not possible without paying.

## Decision

- Create a new project, `educacao-musical` (ref `ltdtyperrzwnnmjzcldg`), in sa-east-1, and pause the old one (`kmizehceqtuzggcfmyfv`, us-west-2). Paused projects don't count against the limit and can be restored for a year.
- Build the schema by running the repository migrations (`0001` to `0031`) in order, so `supabase/migrations/` stays the only schema. The new project's `supabase_migrations.schema_migrations` lists the same versions, so the Deploy workflow finds nothing to apply.
- Copy the data with plain `insert` statements taken from the old project: the 22 `public` tables plus `auth.users` and `auth.identities`, with triggers off (`session_replication_role = replica`) and identity sequences set back to their old values. Passwords keep working because the hashes came along. Sessions and refresh tokens were not copied, so everyone signs in again once. Before the old project was paused, the weekly backup workflow ran and the row counts and checksums of every table were compared; after the load they were identical.
- The Edge Functions `invite-teacher` and `push-notifications` were not deployed to the new project: the API does both ([ADR 0049](0049-invites-and-daily-summary-in-the-api.md)).
- The project ref in `deploy.yml`, `android-apk.yml` and `supabase-backup.yml` changes to the new one. The GitHub secrets `SUPABASE_DB_PASSWORD` and `SUPABASE_PUBLISHABLE_KEY` and the Google Cloud secrets `api-database-url`, `api-database-user`, `api-database-password` and `api-supabase-secret-key` were replaced with the new project's values. The API validates tokens against the JWKS of `SUPABASE_URL`, so it needs nothing else.
- The Auth settings are not part of a database copy and were set by hand in the new project: Redirect URLs, sign-up and e-mail confirmation on, e-mail code length 8 and expiry 86400 s, and ES256 or RS256 signing keys.

## Consequences

- Requests no longer cross the continent: the API and the database are in the same region.
- The Android app has the project URL and key built in, so it needs a new APK (`apps/mobile/docs/android-apk.md`). The old APK stops working while the old project is paused.
- The old project is kept paused for a couple of weeks as the way back, then deleted by hand in the dashboard.
- Migrations merged while the move happened run on the new project, since the Deploy workflow now links to it.
