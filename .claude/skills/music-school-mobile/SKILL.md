---
name: music-school-mobile
description: Implements and maintains the Flutter app in apps/mobile (Android APK and the web build for the owner's iPhone). Use for screens, forms, theme, formatters, domain functions, API calls, widget tests, the APK or the web deploy.
---

# Music school app (apps/mobile)

Read the root `CLAUDE.md` first: it wins over this skill. Run instructions in `apps/mobile/docs/how-to-run.md`, APK in `android-apk.md`, web build in `web-app.md`.

## Before writing code

1. Never start an issue unless Gildo asks. Propose a short plan and wait.
2. Free plans only.
3. Significant decisions get an ADR in `docs/adr/` (0012, 0016, 0028, 0029 cover theme and web).

## Structure

- `lib/screens/`: one screen per file. `lib/domain/`: pure functions with no UI or database, unit-tested.
- `lib/utils.dart` (errors, text) and `lib/formatters.dart` (money, dates, numbers, masks for phone, CPF, money): reuse them, no per-screen copies.
- `lib/api/`: calls to our API only through `api` (`lib/main.dart`, `api_client.dart`); its errors go through `friendlyError`, which shows the 4xx `message` as is (ADR 0037).
- The app also runs on the web: no `dart:io` in `lib/`.
- Reads and writes move to the API one area at a time (issue #158). Billing, the lessons area (the day's lessons, record, make-ups, holidays: `lib/api/lessons_api.dart`), the students (`lib/api/students_api.dart`) and the catalog of instruments, rooms and plans, with the room choice in the make-up form (`lib/api/catalog_api.dart`) the teachers (`lib/api/teachers_api.dart`) the leads (`lib/api/leads_api.dart`) and the weekly slots, in the agenda and the slots screens (`lib/api/schedule_api.dart`) and the enrollments (`lib/api/enrollments_api.dart`), go through the API, whose answer `lib/api/*_mappers.dart` turns into the maps the screens read. The other screens still read Supabase directly with embedded selects until their area is moved (issue #158).

## Theme and layout

- One dark theme in `lib/theme.dart`, with the logo's palette. Only that file defines colors; screens use `Theme.of(context).colorScheme`, never `Color(...)`, `Colors.*` or `BrandColors`.
- `test/theme_test.dart` checks AA contrast: add a pair when a screen uses a new combination.
- Pages get the glow and `SafeArea` from the theme: no `GlowBackground`, `SafeArea` or Scaffold background color. A bottom sheet is not a page: wrap its content in `SafeArea`.
- Lists use a `ListTile` inside a `Card`, rows separated by `SizedBox(height: 8)`, no dividers.
- Text visible to users in Brazilian Portuguese; code and identifiers in English.

## Rules

- Authorization is RLS plus the API; the app hides buttons but never replaces the check.
- No comments in code; the why goes in the docs.
- Handle loading, empty, error and success. Check `mounted` after `await`; dispose controllers.
- Never put the Supabase secret key in the app; the app has only the publishable key and `API_URL` from `config.json`.

## Tests

New logic gets unit tests; new forms get widget tests (`apps/mobile/test`, fakes, no real network). Money, dates and masks go through `formatters.dart` tests.

## Closing the task

1. Branch `type/issue-number-short-description-in-english` from an up-to-date `main`.
2. In `apps/mobile`: `flutter analyze` clean and `flutter test`. Report real results.
3. No emulator, no heavy work on the developer's laptop; test on Chrome or the APK from GitHub Actions.
4. Review agents only for big changes. Push, open the PR and merge it when its checks are green, then tell Gildo (CLAUDE.md, Workflow).
