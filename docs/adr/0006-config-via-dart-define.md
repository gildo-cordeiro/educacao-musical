# 0006. Configuration via dart-define

- Status: Accepted
- Date: 2026-12-06

## Context

The app needs the Supabase URL and key. They should not be hard-coded or committed,
so that the project can be switched (e.g. test vs. production) without code changes.

## Decision

Read `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` with `String.fromEnvironment`, passed at
build time with `--dart-define-from-file=config.json`. `config.json` is in `.gitignore`;
`config.example.json` is committed as a template. Use Supabase's publishable key, never the secret key.

## Consequences

- Every `flutter run`/`flutter build` must include `--dart-define-from-file=config.json`.
- The publishable key ends up inside the app, which is expected: security comes from RLS (ADR 0004).
