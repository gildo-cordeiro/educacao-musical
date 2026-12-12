# 0033. Our own API in Kotlin/Spring; Supabase only for the database and login

- Status: Proposed
- Date: 2026-12-12

## Context

The app talks to Supabase directly. Business rules live in the database (ADR 0005): about 50 SQL functions,
17 triggers, 3 views and about 35 RLS policies. That worked for one school and one app, but the plan now is a platform
for several schools, a student app and a website, plus Pix payments with a webhook from the payment provider.
All of them need the same rules, validations and security, and SQL functions are hard to grow, test and reuse
from a webhook or a scheduled job.

Options considered for login: keep Supabase Auth, move to another free database with its own login (e.g. Neon),
or write our own login. Supabase Auth already holds the owner and teacher logins (e-mail, phone, invites; ADRs 0015, 0031),
its free plan covers 50,000 monthly active users, and our own login would make passwords, resets and lockouts ours to get right.

Options considered for the API: Kotlin with Spring Boot (the developer's main language), or Go (faster start, less memory).

## Decision

- **A server of our own**, in Kotlin with Spring Boot 3, in the `api/` folder of this repository (a monorepo:
  the Flutter app stays at the root, the database in `supabase/`). It becomes the single way the app and future
  websites reach the data.
- **Supabase stays** as the PostgreSQL database and the login service (Supabase Auth). The app keeps
  `supabase_flutter` for signing in, and sends the session's access token to the API.
- **The API checks the token itself** as an OAuth2 resource server, with the project's public keys (JWKS at
  `<SUPABASE_URL>/auth/v1/.well-known/jwks.json`): signature, expiry (`exp`), issuer (`iss`), audience
  (`authenticated`) and a subject (`sub`). It does not call Supabase on each request. This needs the project to sign
  tokens with asymmetric keys (ES256 or RS256, **Settings > JWT Keys** in the dashboard); the legacy shared secret
  is not used.
- **The API connects to PostgreSQL through Supabase's connection pooler**, with the credentials in environment variables.
- **Migrations stay in `supabase/migrations/`**, applied by the existing workflow (ADR 0013). The API runs no migrations
  of its own, and its tests apply the same files.
- **The API checks workflow** (`.github/workflows/api.yml`) builds and tests the API on pull requests that change
  `api/` or `supabase/migrations/`, like the Checks workflow of ADR 0025.
- **Moving logic out of the database is gradual**, one module at a time, with the app working throughout:
  1. Each request runs in a transaction as the `authenticated` role with the token's claims
     (`set local role authenticated` and `request.jwt.claims`), so `auth.uid()`, RLS and today's functions behave
     exactly as they do for the app.
  2. The app moves its calls to the API.
  3. Each module's rules (monthly fees, payments and payouts first, since Pix needs them) become Kotlin code with tests,
     and the SQL function it replaces is dropped by a migration in the same pull request.
  4. Finally, a migration removes the `authenticated` role's direct access through Supabase's automatic REST API,
     so only our API reaches the tables.
- **What stays in the database for good**, as a second barrier that holds even if the API has a bug: foreign keys,
  unique indexes, the exclusion constraints that stop two classes in the same room or with the
  same teacher at the same time. Check constraints were on this list until ADR 0034 moved them to the API, and RLS until
  ADR 0035 moved authorization there too.

This supersedes, from ADR 0003, "no server to build or maintain" and the app talking to Supabase directly; and,
from ADR 0005, keeping business rules (payouts on payment, invoice generation) in SQL functions and triggers,
together with the SQL functions of ADRs 0010 (`generate_invoices`) and 0021 (`generate_lessons`); they move to the API module by module. ADR 0005's exclusion constraints stay in the database. ADR 0004 holds until
this plan's last step, when ADR 0035 replaces it.

Hosting is decided separately, in ADR 0036 (Google Cloud Run in São Paulo).

## Consequences

- One place for business rules, validations and the Pix webhook, testable with JUnit against a real PostgreSQL
  (Testcontainers) and reusable by every client.
- A server to run, monitor and pay for if usage grows, and one more language in the repository.
- Until the migration ends, rules live in two places (SQL and Kotlin); each module's pull request must move a rule
  whole and drop the SQL version, so it never runs twice.
- While the app still reaches the tables directly, the database rules keep protecting the data on their own.
- Login keeps depending on Supabase. Moving away from it later would mean moving the logins too, but the API
  depends only on a standard JWKS, so that change stays in configuration.
