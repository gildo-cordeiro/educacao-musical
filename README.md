# Music School App

Android app (Flutter, also published as a web app for iPhones) with a cloud backend (Supabase) to run a small music school:
students, leads and trial classes, enrollments, monthly fees, teacher payouts, attendance and class reports.
The app's screens are in Brazilian Portuguese.

## Quick start

1. Set up Supabase: [apps/mobile/docs/how-to-run.md](apps/mobile/docs/how-to-run.md#1-supabase).
2. In `apps/mobile/`, copy `config.example.json` to `config.json` and fill in your Supabase URL and publishable key (`API_URL` already points to the published API).
3. Run:

   ```
   cd apps/mobile
   flutter pub get
   flutter run -d chrome --dart-define-from-file=config.json
   ```

## Documentation

- [How to run](apps/mobile/docs/how-to-run.md): Supabase setup, running on Chrome or on a phone over USB, tests (app, database, API), common problems.
- [Architecture](docs/architecture.md): folders, how login works, database rules.
- [Workflow](docs/workflow.md): branches, reviewing before a pull request, git cheat sheet.
- [Database migrations](docs/migrations.md): how migrations reach Supabase, GitHub secrets, adding a migration.
- [Android APK](apps/mobile/docs/android-apk.md): the APK built by GitHub Actions, the signing key, downloading and installing it on a phone.
- [Web app (iPhone)](apps/mobile/docs/web-app.md): the web version published to Cloudflare Pages, one-time setup, adding it to an iPhone's home screen.
- [Notifications](docs/notifications.md): the owner's daily money summary on the phone, trying it, what to do if it stops.
- [Production](docs/production.md): the Supabase project, owner login, free plan limits, weekly backups.
- [API deploy](apps/api/docs/deploy.md): the API on Google Cloud Run, one-time Google Cloud setup, deploys and rollback.
- [API](apps/api/README.md): our own server in `apps/api/` (Kotlin, Spring Boot), its endpoints, running its tests and running it against Supabase.
- [Edge Functions and teacher invites](docs/edge-functions.md): inviting a teacher with a code sent by WhatsApp, deploying functions, one-time setup.
- Architecture Decision Records (why things are the way they are; new ones start from [the template](docs/adr/template.md)):
  - [0001 Record architecture decisions](docs/adr/0001-record-architecture-decisions.md)
  - [0002 Flutter for the app](docs/adr/0002-flutter-for-the-app.md)
  - [0003 Supabase as backend](docs/adr/0003-supabase-as-backend.md)
  - [0004 Authorization with Row Level Security](docs/adr/0004-authorization-with-row-level-security.md)
  - [0005 Business rules in the database](docs/adr/0005-business-rules-in-the-database.md)
  - [0006 Configuration via dart-define](docs/adr/0006-config-via-dart-define.md)
  - [0007 English code, Portuguese UI](docs/adr/0007-english-code-portuguese-ui.md)
  - [0008 Review agents at the end of every implementation](docs/adr/0008-review-agents.md)
  - [0009 Teachers read only their own teacher row](docs/adr/0009-teachers-read-only-their-own-row.md)
  - [0010 Invoices are generated on demand](docs/adr/0010-invoice-generation-on-demand.md)
  - [0011 Teachers record only the trial class result](docs/adr/0011-teachers-record-only-the-trial-result.md)
  - [0012 Dark theme based on the school's logo](docs/adr/0012-dark-theme-from-the-logo.md)
  - [0013 Migrations are applied by GitHub Actions](docs/adr/0013-migrations-applied-by-github-actions.md)
  - [0014 The Android APK is built by GitHub Actions](docs/adr/0014-apk-built-by-github-actions.md)
  - [0015 Teacher logins are created by an invite code from an Edge Function](docs/adr/0015-teacher-logins-by-invite.md)
  - [0016 "Palco" look: gold glow, glass surfaces and the Outfit font](docs/adr/0016-palco-look.md)
  - [0017 Weekly slots are saved together with the enrollment](docs/adr/0017-weekly-slots-saved-with-the-enrollment.md)
  - [0018 Errors are translated to Portuguese in one app helper](docs/adr/0018-error-messages-in-portuguese.md)
  - [0021 Lessons are generated when a day is opened](docs/adr/0021-lessons-generated-when-a-day-is-opened.md)
  - [0022 Attendance and the lesson report are saved together, by the lesson's teacher](docs/adr/0022-attendance-and-report-saved-together.md)
  - [0023 Make-up lessons are ordinary lessons linked to the absence](docs/adr/0023-make-up-lessons-linked-to-the-absence.md)
  - [0024 Teachers read enrollments and guardians through views without the fee and the CPF](docs/adr/0024-teacher-views-without-fee-and-cpf.md)
  - [0025 Checks run on pull requests](docs/adr/0025-checks-on-pull-requests.md)
  - [0026 One Supabase project, with weekly backups by GitHub Actions](docs/adr/0026-one-supabase-project-with-weekly-backups.md)
  - [0027 The release APK is signed with a key kept in GitHub secrets](docs/adr/0027-release-apk-signed-with-a-kept-key.md)
  - [0028 Edge to edge with transparent system bars; pages in a SafeArea](docs/adr/0028-pages-edge-to-edge-with-safe-area.md)
  - [0029 A web version for iPhones, published to Cloudflare Pages](docs/adr/0029-web-app-on-cloudflare-pages.md)
  - [0030 Web Push for the owner's daily money summary](docs/adr/0030-web-push-daily-summary.md)
  - [0031 Two owners: the school owner and the developer](docs/adr/0031-two-owners.md)
  - [0032 Delete only records without history](docs/adr/0032-delete-only-without-history.md)
  - [0033 Our own API in Kotlin/Spring; Supabase only for the database and login](docs/adr/0033-own-api-with-supabase-for-database-and-login.md)
  - [0034 The API is organized by business area, with plain SQL and no hexagonal layers](docs/adr/0034-api-organized-by-business-area.md)
  - [0035 Authorization moves to the API; RLS policies are dropped at the end of the migration](docs/adr/0035-authorization-in-the-api.md)
  - [0036 The API runs on Google Cloud Run in São Paulo, as a native image](docs/adr/0036-api-on-cloud-run-in-sao-paulo.md)
  - [0037 The API's error messages are shown to users as they come](docs/adr/0037-api-error-messages-shown-to-users.md)
  - [0038 Each application lives in `apps/`, with its own docs](docs/adr/0038-applications-in-apps-folder.md)

## Glossary

| Term | Meaning |
|------|---------|
| Branch | A separate line of work in git. Each task gets its own branch. |
| Commit | A saved snapshot of changes, with a message. |
| Pull request (PR) | A request to merge a branch into `main`, where changes are reviewed. |
| APK | The Android app file, installed directly on a phone without the Play Store. |
| GitHub Actions | Scripts GitHub runs on its servers (APK build, web app, migrations). |
| Cloudflare Pages | Free host where the web app is published (ADR 0029). |
| Cloud Run | Google's service that runs the API and charges per request; it stops when nobody calls it (ADR 0036). |
| Supabase | Hosted PostgreSQL database plus login, used as the app's backend. |
| RLS (Row Level Security) | Database rules that decide which rows each logged-in user can see or change. |
| Migration | A SQL file in `supabase/migrations/` that creates or changes the database. |
| Web Push / service worker | How a browser receives notifications: `apps/mobile/web/sw.js` is the small script that shows them, even with the app closed. VAPID keys sign each notification (ADR 0030). |
| Edge Function | Small server code that runs on Supabase (`supabase/functions/`), for what the app can't do itself, such as inviting a teacher or sending notifications. |
| Owner / Teacher | The two user roles (dono / professor in the app). |
| Instrument / Room / Plan | Instrumento / sala / plano in the app. A plan's "preço de bateria" and "preço padrão" are `drums_price` and `standard_price`; the instrument's `price_tier` picks one. |
| Lesson / Holiday | Aula / feriado in the app (`lessons`, `holidays`). A lesson's `status` is `scheduled`, `held` (Dada) or `cancelled` (Cancelada) (`makeup` is unused); on a holiday it shows "Feriado" and counts as given. |
| Make-up lesson | Reposição in the app: a lesson with `makeup_for_id` set to the missed lesson, for one student (ADR 0023). |
| Attendance / Report | Presença / relatório da aula in the app (`attendance`, `lessons.report`). An attendance `status` is `present` (Presente), `absent` (Falta) or `absent_makeup` (Falta com reposição), with an optional `note` (Observação). |
