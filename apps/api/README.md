# Music school API

Our own server (Kotlin, Spring Boot 3), why it exists and how logic moves into it: [ADR 0033](../../docs/adr/0033-own-api-with-supabase-for-database-and-login.md).
Supabase stays the database and the login: the API checks the Supabase access token the app already has,
and runs each request's database work as that user, so RLS and the SQL functions still apply.

## Endpoints

| Method and path | Login | What it does |
|-----------------|-------|--------------|
| `GET /actuator/health` | no | `{"status":"UP"}` when the API is running. It doesn't check the database. |
| `GET /me` | yes | The signed-in user's row in `profiles` (`id`, `name`, `role`), read through RLS, and their school (`schoolId`, `schoolName`, from `current_school_id()`; null when the login belongs to no school or to more than one, ADR 0039); 404 if the login has no profile. The app's home screen loads the profile from here. |

Every other path needs a token. A missing, expired, badly signed or foreign token gets **401**.

## Code

How new code is organized (one package per business area, controller, service and repository, plain SQL):
[ADR 0034](../../docs/adr/0034-api-organized-by-business-area.md). The files below are in the root package, code shared by every area, except `profiles/`.

| File | What it is |
|------|------------|
| `SecurityConfig.kt` | Health is open, everything else needs a Supabase token. The token is checked with the project's public keys (JWKS): signature (ES256 or RS256), `exp`, `iss`, `aud = authenticated` and `sub`. |
| `UserDatabase.kt` | `asUser(jwt) { sql -> ... }` runs the work in a transaction as the `authenticated` role, with the token's claims set like Supabase does (`request.jwt.claims`), so `auth.uid()` and RLS work, with the 8-second statement timeout Supabase gives that role. Use it for every query made for a user, and don't call it inside another transaction (it refuses). |
| `profiles/` | `GET /me`, the smallest example of an area: `ProfileController` (HTTP only), `ProfileService` (opens the `asUser` transaction) and `ProfileRepository` (the query). |
| `SupabaseProperties.kt` | `supabase.url`, from which the issuer and the JWKS address are derived. |

## Why the code is the way it is

The code has no comments (see `CLAUDE.md`); the reasons behind its less obvious choices are here.

**Tokens (`SecurityConfig.kt`)**
- Supabase signs access tokens with ES256 by default; RS256 is the other asymmetric choice in its dashboard. No other algorithm is accepted, so an HS256 or unsigned token gets 401.
- CSRF protection is off because the API takes bearer tokens only, never cookies, so there is no session for a forged request to ride on.
- CORS lets the web app, which is on another site (Cloudflare Pages), call the API from the browser. Only the listed sites are allowed, with the `Authorization` and `Content-Type` headers. The Android app isn't a browser and isn't affected.

**Errors shown in the app**
- The app shows the `message` field of a 4xx answer's JSON as is, like the Portuguese messages raised by our SQL (ADR 0018), except on 401 and 403, which get the app's own session and permission texts ([ADR 0037](../../docs/adr/0037-api-error-messages-shown-to-users.md)). New endpoints that refuse a request for a business reason answer with a `message` in Portuguese.
- Spring's own error answers leave `message` empty because `server.error.include-message` isn't set, so the app shows its own text for those. Don't set it: Spring's English messages would reach users.

**Database as the user (`UserDatabase.kt`)**
- It works the way Supabase's REST API does, so RLS and the SQL functions apply exactly as they do for the app (step 1 of the migration in ADR 0033).
- `set local` and `set_config(..., true)` end with the transaction, so nothing is left on the connection for the next request.
- `asUser` refuses to run inside an outer transaction because the role and claims would then last until that outer transaction ends.
- `SET ROLE` doesn't apply the role's own settings, so the 8-second `statement_timeout` Supabase gives `authenticated` is set by hand.
- Both `request.jwt.claims` and `request.jwt.claim.sub` are set: Supabase's `auth.uid()` reads the first, the local test stub (`supabase/tests/auth_stub.sql`) the second.
- The `@Suppress("UNCHECKED_CAST")` is there because `TransactionTemplate.execute` is typed as nullable for Java callers; it returns whatever the work returns.

**Configuration (`application.yml`, `build.gradle.kts`)**
- The database health check is off: health says whether the API is up, and a paused Supabase project shouldn't make the host restart the API.
- Spring Boot 3.5 manages Kotlin 1.9, so `kotlin.version` is set to keep Kotlin's libraries on the plugin's version.
- The tests read `supabase/` (the `supabaseDir` property) so they build the database from the same files as production.

**Tests (`ApiTestBase.kt`)**
- The database and the stand-in JWKS start once for all tests.
- The pool has one connection, so a test can see whether a request left a role or claims behind on it.
- The test users are inserted into `auth.users`, and the trigger there creates their profiles: the first login becomes the owner, the next a teacher, and each joins the school created by migration 0022 (Educação Musical).

**Checks (`.github/workflows/api.yml`)**
- They run on pull requests only, and only when the API or the schema it is tested against changes (ADRs 0025, 0033). Testcontainers uses the runner's Docker for PostgreSQL.
- The `native-image` job builds the Docker image and starts it with placeholder settings: the JVM tests can't show that the native image starts, and health doesn't touch the database, so no database is needed. It checks health answers `UP` and `/me` without a token answers 401.

**Native image (`Dockerfile`, `build.gradle.kts`)**
- The build stage installs `findutils` because `gradlew` needs `xargs`, which the slim GraalVM image may not have.
- It resolves the dependencies before copying the source, so a local rebuild after a code change reuses that layer. In CI every run starts fresh.
- `-H:+StaticExecutableWithDynamicLibC` (GraalVM for JDK 21 names it this way, behind `-H:+UnlockExperimentalVMOptions`) links everything except glibc into the binary, so the small distroless base image, which has glibc and little else, is enough. The `nonroot` variant runs it without root.
- `--enable-https` is needed for the API to fetch Supabase's public keys (JWKS) over HTTPS; a native image leaves it off by default.
- `-march=compatibility` builds for any x86-64 machine, so the same image runs on Fly.io (plan B in ADR 0036) or older hardware.
- `processTestAot` is off: the tests run on the JVM, and preparing them for a native build would start their PostgreSQL during the build.
- The native image is only started, never sent a real token, in the checks: a problem on the token path shows on the first request with one.
- `server.port` reads `PORT` because Cloud Run says which port to listen on through it.

**Deploy (`.github/workflows/api-deploy.yml`)**
- The `secrets` job only decides whether to deploy, like `web-app.yml`: without the Google Cloud secrets, or off `main`, the deploy is skipped with a warning instead of failing.
- Deploys don't cancel each other (`cancel-in-progress: false`), so a deploy is never stopped halfway.
- The new revision gets no traffic until its checks pass at its `candidate` tag address; `--to-latest` then also undoes an earlier rollback. The first deploy creates the service, where `--no-traffic` isn't allowed.
- A change only to `apps/api/README.md` or `apps/api/docs/` doesn't deploy.
- The Supabase URL is written in the workflow like in `web-app.yml` and `android-apk.yml`; it isn't a secret. The database settings are, and Cloud Run reads them from Secret Manager.
- Images are tagged with the commit's SHA, so each revision shows exactly which code it runs.

## Tests

```
cd apps/api
./gradlew build
```

Needs Java 21 and Docker. The tests start PostgreSQL 17 in Docker (Testcontainers) and build it like
`supabase/tests/run.sh`: the roles, `supabase/tests/auth_stub.sql`, then every file in `supabase/migrations/`.
The API has no migrations of its own. A small local server stands in for Supabase's JWKS with a test key, so no
Supabase project is needed.

On pull requests that touch `apps/api/` or the migrations, the **API checks** workflow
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
| `CORS_ALLOWED_ORIGINS` | Optional. Sites whose pages may call the API from the browser, separated by commas; `*` matches any part. Default: the web app (`https://educacao-musical.pages.dev`) and `http://localhost:[*]` (any local port, for `flutter run -d chrome`). |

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

The port is 8080 unless `PORT` is set (Cloud Run sets it).

## Native image and deploy

In production the API is a GraalVM native image, built by `apps/api/Dockerfile` and deployed to Google Cloud Run in
São Paulo ([ADR 0036](../../docs/adr/0036-api-on-cloud-run-in-sao-paulo.md)). Setup, deploys and rollback:
[docs/deploy.md](docs/deploy.md).

Optional, since CI builds and starts it on every pull request: to build and start the image locally (Docker, several minutes and about 6 GB of memory for the build):

```
cd apps/api
docker build -t music-school-api .
docker run -p 8080:8080 -e SUPABASE_URL=... -e DATABASE_URL=... -e DATABASE_USER=... -e DATABASE_PASSWORD=... music-school-api
```
