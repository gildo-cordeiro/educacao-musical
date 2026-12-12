# Music school API

Our own server (Kotlin, Spring Boot 3), why it exists and how logic moves into it: [ADR 0033](../docs/adr/0033-own-api-with-supabase-for-database-and-login.md).
Supabase stays the database and the login: the API checks the Supabase access token the app already has,
and runs each request's database work as that user, so RLS and the SQL functions still apply.

## Endpoints

| Method and path | Login | What it does |
|-----------------|-------|--------------|
| `GET /actuator/health` | no | `{"status":"UP"}` when the API is running. It doesn't check the database. |
| `GET /me` | yes | The signed-in user's row in `profiles` (`id`, `name`, `role`), read through RLS; 404 if the login has no profile. |

Every other path needs a token. A missing, expired, badly signed or foreign token gets **401**.

## Code

| File | What it is |
|------|------------|
| `SecurityConfig.kt` | Health is open, everything else needs a Supabase token. The token is checked with the project's public keys (JWKS): signature (ES256 or RS256), `exp`, `iss`, `aud = authenticated` and `sub`. |
| `UserDatabase.kt` | `asUser(jwt) { sql -> ... }` runs the work in a transaction as the `authenticated` role, with the token's claims set like Supabase does (`request.jwt.claims`), so `auth.uid()` and RLS work, with the 8-second statement timeout Supabase gives that role. Use it for every query made for a user, and don't call it inside another transaction (it refuses). |
| `MeController.kt` | `GET /me`, the smallest example of the two above together. |
| `SupabaseProperties.kt` | `supabase.url`, from which the issuer and the JWKS address are derived. |

## Tests

```
cd api
./gradlew build
```

Needs Java 21 and Docker. The tests start PostgreSQL 17 in Docker (Testcontainers) and build it like
`supabase/tests/run.sh`: the roles, `supabase/tests/auth_stub.sql`, then every file in `supabase/migrations/`.
The API has no migrations of its own. A small local server stands in for Supabase's JWKS with a test key, so no
Supabase project is needed.

On pull requests that touch `api/` or the migrations, the **API checks** workflow
(`.github/workflows/api.yml`) runs the same build.

## Running it against Supabase

Set these environment variables, then `./gradlew bootRun` (port 8080):

| Variable | Value |
|----------|-------|
| `SUPABASE_URL` | The project URL, `https://<project-ref>.supabase.co`, no trailing slash. |
| `DATABASE_URL` | The pooler in transaction mode: `jdbc:postgresql://<pooler-host>:6543/postgres?prepareThreshold=0` (host from **Connect** in the dashboard). |
| `DATABASE_USER` | `postgres.<project-ref>` |
| `DATABASE_PASSWORD` | The database password. Never commit it. |
| `DATABASE_POOL_SIZE` | Optional, default 5. |

`prepareThreshold=0` is needed because the transaction-mode pooler can hand each transaction a different server
connection, so prepared statements can't be kept.

Try it with a token from a signed-in session (e.g. the app's `Supabase.instance.client.auth.currentSession?.accessToken`):

```
curl http://localhost:8080/actuator/health
curl -H "Authorization: Bearer <access token>" http://localhost:8080/me
```

**Before the first real use**, check in the Supabase dashboard, **Settings > JWT Keys**, that the project signs
tokens with an asymmetric key (ES256 or RS256). With only the legacy shared secret, the JWKS has no key the API can
use and every request gets 401.

Deploying (Cloud Run, São Paulo) is issue #97.
