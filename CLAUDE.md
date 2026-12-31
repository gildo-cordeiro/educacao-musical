# CLAUDE.md

Music school management app: Flutter (Android APK, and a web app for the owner's iPhone) + Supabase (PostgreSQL, Auth, RLS),
and our own API in `apps/api/` (Kotlin, Spring Boot 3), which is taking over the business rules (ADR 0033).
Users are the school owner and teachers. Requirements and backlog are GitHub issues, in milestones **MVP** and **Phase 2**.

Each application lives in `apps/` with its own docs (ADR 0038): the Flutter app in `apps/mobile/`, the API in `apps/api/`.
What serves all of them stays at the root: `supabase/`, `.github/`, `docs/` (architecture, ADRs, migrations, production).

## Commands

From the repository root:

```
cd apps/mobile && flutter pub get
cd apps/mobile && flutter analyze
cd apps/mobile && flutter test
cd apps/mobile && flutter run -d chrome --dart-define-from-file=config.json
PGHOST=localhost PGUSER=postgres supabase/tests/run.sh   # database tests, local PostgreSQL
cd apps/api && ./gradlew build                            # API build and tests (needs Docker)
```

`apps/mobile/config.json` (gitignored, copy of `apps/mobile/config.example.json`) holds `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` and `API_URL`.

## Database migrations

- Schema changes go in a new file in `supabase/migrations/`, numbered with four digits (not `supabase migration new`).
  Never edit a migration that has been run; write a new one.
- Migrations are applied by a GitHub Action (`supabase db push`) when a change to `supabase/migrations/`
  is merged into `main`, after the database tests pass (ADR 0013, `docs/migrations.md`).
  If a run fails, or its one-time setup isn't done yet, point Gildo to `docs/migrations.md`.
- Never tell Gildo to run a migration by hand in the Supabase SQL Editor (the read-only check script
  in `docs/migrations.md` is fine).
- Edge Functions (`supabase/functions/`) are deployed by the Deploy workflow on merge into `main` (ADR 0015, `docs/edge-functions.md`).
  `invite-teacher` and `push-notifications` are no longer called: the API does both (ADR 0049) and they stay only until a follow-up removes them.
  The Supabase secret key lives in the API (Secret Manager), never in the app.

## Conventions

- Code, database names, docs and ADRs in English. Everything the user sees in Brazilian Portuguese
  (screen text, database and API error messages, seed data). Term mapping: `docs/adr/0007-english-code-portuguese-ui.md`.
  Those texts are for the school's staff, not for developers: no technical words such as API, banco, servidor, token or chave (Gildo, 2026-12-31). Say what the person can do or what happened, in everyday words.
- No comments in code. Anything worth explaining, such as the *why* of a non-obvious choice, goes in the docs:
  `docs/`, an ADR, the app's `docs/` or its README (e.g. `apps/api/README.md`).
- Authorization lives in RLS, business rules in the database (ADRs 0004, 0005). New tables need RLS and policies. New business tables also need a required `school_id`, its index and the `set_school_id` trigger, and their unique rules must include `school_id` (ADR 0039).
  Rules are moving to the API one module at a time (ADR 0033): API code reaches the database through
  `UserDatabase.asUser`, so RLS still applies (the one exception is `ServiceDatabase.run`, which skips RLS and is only for writes a
  login can't make itself, such as creating a school, ADR 0045); the API never runs migrations (`supabase/migrations/` stays the only schema).
  API code goes in one package per business area with controller, service and repository; rules only in services,
  plain SQL only in repositories, no JPA (ADR 0034). New validations go in the service, not in new check constraints.
  Shared foundation (ADR 0040, `apps/api/README.md`): controllers take a `UserToken` (never `Jwt`) and return response DTOs;
  repositories take the `UserSql` that `asUser` hands out (never a `JdbcClient`); services refuse with `ApiException`
  subclasses and a Portuguese message, and check roles with `sql.caller`; request DTOs use Bean Validation with Portuguese messages.
  Never use `!!`: a request DTO field that Bean Validation requires is declared non-null with a neutral default (`val name: String = ""` with `@NotBlank`), so a missing field still gets the Portuguese 400 message.
  Authorization moves with each module (ADR 0035): the service checks the caller's role and every query filters by the
  caller; each endpoint gets access tests (owner, teacher, other teacher). RLS policies are dropped only at ADR 0033's last step.
- Paths that start with `lib/`, `test/`, `assets/`, `web/`, `android/` or `ios/` are inside `apps/mobile/`. Screens go in `lib/screens/`, one per file. Shared helpers: `lib/utils.dart` (errors, text) and
  `lib/formatters.dart` (money, dates, numbers, input masks for phone, CPF and money fields). Reuse them instead of writing new ones per screen.
  Business logic without UI or database goes in `lib/domain/` as pure functions, so it can be unit-tested.
- The app calls our API only through `api` (`lib/main.dart`, `lib/api/api_client.dart`); its errors go through `friendlyError` like any other (ADR 0037).
- The app also runs on the web (the owner's iPhone, ADR 0029): no `dart:io` in `lib/`.
- Theme (ADRs 0012, 0016): one dark theme in `lib/theme.dart` with the logo's palette (gold, black, white/silver).
  Only that file defines colors; screens use `Theme.of(context).colorScheme`, never `Color(...)`, `Colors.*`
  or `BrandColors`. `test/theme_test.dart` checks contrast (AA); add a pair when a screen uses a new combination.
  Pages get the gold glow and a `SafeArea` from the theme (ADR 0028): don't wrap screens in `GlowBackground` or `SafeArea`,
  or give a Scaffold a background color. Bottom sheets aren't pages: wrap a sheet's content in `SafeArea`.
  For the glass look use `Card` (list rows: a `ListTile` inside a `Card`, separated by `SizedBox(height: 8)`, not dividers).
- New logic gets unit tests; new forms get widget tests; new RLS rules or SQL functions get a test in `supabase/tests/`; a migration that moves existing data gets one in `supabase/tests/migrations/`, named after it.
- Significant decisions get an ADR in `docs/adr/` (copy `template.md`). Docs index is the root `README.md`; no README inside a `docs/` folder.
  Docs about one application go in its own `docs/` (`apps/mobile/docs/`, `apps/api/docs/`); docs for the whole project go in `docs/`.

## Skills

`.claude/skills/` has one skill per app with the "how to implement": `music-school-api`, `music-school-mobile` and `music-school-web` (a proposal until Gildo approves the React app). They follow this file; if they conflict, this file wins.

## Workflow

- Never start an issue unless Gildo asks for it. Issues are written in Brazilian Portuguese.
- One branch per issue, from an up-to-date `main`. Reference the issue in commits.
  Branch names are `type/issue-number-short-description-in-english`, with type `feat`, `fix`, `chore`, `docs`,
  `refactor` or `test` (e.g. `feat/79-create-new-school`). Every PR follows `.github/pull_request_template.md`, written in Brazilian Portuguese.
- Before pushing: `flutter analyze` clean; test SQL changes against a local PostgreSQL when possible;
  `./gradlew build` in `apps/api/` when the API or the migrations change.
- At the end of every implementation, run both review agents in `.claude/agents/`: `code-reviewer`
  and `docs-reviewer`. Fix their blockers and should-fix findings (or explain why not).
- Push the branch, open the PR and merge it yourself once its checks are green (Gildo allowed it on 2026-12-31), then tell him,
  with a summary of the reviewers' findings. A screen that changes how it looks is still shown to Gildo as a design and approved
  before it is built. Changes outside the PR itself (switching the site's address, moving the database, anything else in production)
  still wait for his go-ahead. When another deploy is running, wait for it to finish before merging.
- The APK is built in GitHub Actions, only when started by hand (`apps/mobile/docs/android-apk.md`, ADR 0014); Gildo installs it on his phone from there.
- The web app (the owner's iPhone) is published to Cloudflare Pages by an Action on merge into `main` (`apps/mobile/docs/web-app.md`, ADR 0029).
- The API is deployed to Google Cloud Run by an Action on merge into `main` (`apps/api/docs/deploy.md`, ADR 0036); if a deploy fails or its one-time setup isn't done, point Gildo to that doc.
- Manual testing is on Chrome or a real phone (APK from GitHub Actions, or over USB). Never use or set up an Android emulator,
  and don't run heavy work on the developer's laptop.
