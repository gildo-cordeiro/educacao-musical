# 0049. Teacher invites, Web Push and the daily summary move to the API

- Status: Accepted
- Date: 2026-12-13

## Context

Issue #100. `invite-teacher` and `push-notifications` were Edge Functions (ADRs 0015, 0030) because they need Supabase's
secret key, with the rules split between them and SQL functions (`check_teacher_invite`, `link_teacher_login`,
`daily_notifications`, `save_push_subscription`, ...). The API (ADR 0033) can hold that key and the rules.

## Decision

- **Invite**: `POST /teachers/{id}/invite` (package `teachers/`). The service checks the caller is the school's administrator and
  the teacher is in the school (404 otherwise, ADR 0042), and that the phone isn't another teacher's login (409); then it
  follows the Edge Function's steps through `AuthAdmin` (Supabase's admin REST API, called with the secret key): create or
  reuse the login, link it, answer a one-time code. Reading `auth.users` and linking the login use `ServiceDatabase.run`,
  since no login can read that table or write `teachers.profile_id`; this widens ADR 0045's exception to "reads and writes a
  login can't make, and work with no login at all (scheduled jobs)". `join_teacher_school` stays in SQL until the teachers module moves.
- Push subscriptions are also saved and removed with `ServiceDatabase.run`: RLS lets no login write `push_subscriptions`, and the
  old RPCs were `security definer`. The invite refuses a login that already holds a role in another school (409), so an
  administrator can't take over someone else's account by typing their address.
- **Web Push** (package `notifications/`): `GET /push/public-key`, `PUT` and `DELETE /push/subscription`. The VAPID keys stay in
  `push_keys`, in the same JWK format, so phones already subscribed keep working. The encryption (RFC 8291, `aes128gcm`) and the
  VAPID token use only the JDK's cryptography, because a library with its own provider is a risk for the native image; a test
  checks the RFC's own example.
- **Daily summary** (a failure creating invoices is logged and doesn't stop the summaries): `POST /jobs/daily-summary`, protected by a shared token (`X-Job-Token` against `JOBS_TOKEN`, from Secret
  Manager), not a login. The existing GitHub Actions cron calls it: it costs nothing, needs no new Google Cloud service, and
  Cloud Scheduler can replace it later with the same call. The service creates the month's invoices for all schools
  (`InvoiceService.generateForAllSchools`, so the SQL copy of the rule can go), builds each school's summary from queries filtered
  by school, marks the day first (once per school and day, as before) and sends to that school's administrators only.
- `UserSql` and `ServiceSql` implement `SqlSession`, so a repository query can serve both; ADR 0040's rule that repositories never
  take a `JdbcClient` still holds.
- The two new secrets are optional at deploy time: without them the deploy warns and the endpoints answer with an error, so
  merging doesn't break the deploy before the one-time setup (`apps/api/docs/deploy.md`, step 8).
- The Edge Functions and the SQL functions they used are **not removed here**, as the issue asks: a follow-up PR drops them after the
  new app is in production, because an installed APK still calls them.

## Consequences

- The app calls the API for invites and push; `FunctionException` handling and the role header on `supabase.functions` are gone.
- Until the follow-up, the invite and summary rules exist twice (API and SQL/Edge Function); only the API's is used.
- Sending pushes now runs on Cloud Run: each call is one short request, inside the free tier.
- The native image of the new code is built by the **API checks** workflow but its cryptography only runs for real after a deploy:
  check **Ativar avisos** on the iPhone and the morning summary after the first deploy.
