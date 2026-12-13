# 0038. Each application lives in `apps/`, with its own docs

- Status: Accepted
- Date: 2026-12-13

## Context

The repository started as one Flutter app with Supabase. With our own API (ADR 0033) it holds two applications,
and the Flutter project's files (`lib/`, `pubspec.yaml`, `android/`, …) sat at the root beside the API's folder,
`supabase/` and the docs. It was hard to tell what belonged to which application, and the docs mixed
how to run the app with how to deploy the API.

## Decision

- Each application is a folder in `apps/`: the Flutter app in `apps/mobile/`, the API in `apps/api/`.
- An application's own docs live with it: its `README.md` and a `docs/` folder (`apps/mobile/docs/`: running the app,
  the APK, the web app; `apps/api/docs/`: deploy).
- What serves every application stays at the root: `supabase/` (schema, tests, Edge Functions), `.github/`,
  `CLAUDE.md`, the root `README.md` (the index of all docs) and `docs/` (architecture, ADRs, migrations, production, workflow).
- Workflows run each application's commands in its folder and trigger on its paths.

## Consequences

- A new application (for example an admin site) is a new folder in `apps/` with its own docs and workflow.
- The `flutter` commands run in `apps/mobile/`, and `config.json` goes there.
- ADRs written before this one name paths from before the move: there, `lib/`, `test/`, `assets/`, `web/`,
  `android/`, `ios/`, `pubspec.yaml`, `analysis_options.yaml`, `config.example.json` and `config.json` are now under `apps/mobile/`, `api/` is `apps/api/`,
  and `docs/how-to-run.md`, `docs/android-apk.md`, `docs/web-app.md` and `docs/api-deploy.md` moved to the applications' `docs/`.
- The root `README.md` only describes the layout and points to each application's docs and to `docs/`. It no longer lists the ADRs
  (the `docs/adr/` folder does), and the glossary that older ADRs call the README glossary is now `docs/glossary.md`.
