# CLAUDE.md

Music school management app: Flutter (Android first, also web) + Supabase (PostgreSQL, Auth, RLS).
Users are the school owner and teachers. Requirements live in GitHub issues (milestones **MVP** and **Phase 2**).

## Commands

```
flutter pub get
flutter analyze
flutter test
PGHOST=localhost PGUSER=postgres supabase/tests/run.sh   # database tests, local PostgreSQL
flutter run -d chrome --dart-define-from-file=config.json
```

`config.json` (gitignored, copy of `config.example.json`) holds `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
Schema changes go in a new numbered file in `supabase/migrations/` (four digits, not `supabase migration new`);
never edit a migration that has been run. Merging into `main` applies them to Supabase (`docs/migrations.md`).

## Conventions

- Code, database names, comments, docs and ADRs in English. Everything the user sees in Brazilian Portuguese
  (screen text, database error messages, seed data). Term mapping: `docs/adr/0007-english-code-portuguese-ui.md`.
- Few comments: only the *why* of something non-obvious. No comments that restate the code.
- Authorization lives in RLS, business rules in the database (ADRs 0004, 0005). New tables need RLS and policies.
- Screens go in `lib/screens/`, one per file. Shared helpers: `lib/utils.dart` (errors, text) and
  `lib/formatters.dart` (money, dates, numbers). Reuse them instead of writing new ones per screen.
  Business logic without UI or database goes in `lib/domain/` as pure functions, so it can be unit-tested.
- Colors come from `Theme.of(context).colorScheme`. Only `lib/theme.dart` defines colors; screens don't use
  `Color(...)`, `Colors.*` or `BrandColors` directly.
- New logic gets unit tests; new forms get widget tests; new RLS rules or SQL functions get a test in `supabase/tests/`.
- Significant decisions get an ADR in `docs/adr/` (copy `template.md`). Docs index is the root `README.md`; no README inside `docs/`.

## Workflow

- One branch per issue, from `main`. Reference the issue in commits.
- Push the branch but **do not open a PR** until the owner (Gildo) has reviewed it locally and approved.
- Before pushing: `flutter analyze` clean; test SQL changes against a local PostgreSQL when possible.
- At the end of every implementation, run both review agents in `.claude/agents/`: `code-reviewer`
  and `docs-reviewer`. Fix their blockers and should-fix findings (or explain why not), then report
  to Gildo with a summary of what they found.
- Manual testing is on Chrome or a real phone over USB. Never use or set up an Android emulator,
  and don't run heavy work on the developer's laptop.
