# Music School App

An app to run a small music school: students, leads and trial classes, enrollments, monthly fees,
teacher payouts, attendance and class reports. It is used by the school owner and the teachers.
It runs on Android phones and, on iPhones, as a web app. Its screens are in Brazilian Portuguese.

## How the repository is organized

| Folder | What it holds |
|--------|---------------|
| [`apps/mobile/`](apps/mobile/) | The Flutter app (Android APK and web app). |
| [`apps/api/`](apps/api/) | Our own API (Kotlin, Spring Boot), on Google Cloud Run. |
| [`supabase/`](supabase/) | The database: migrations, tests and Edge Functions. Supabase also handles login. |
| [`docs/`](docs/) | Docs for the whole project and the decision records (ADRs). |
| [`.github/workflows/`](.github/workflows/) | Checks, builds, deploys and scheduled jobs (daily summary, backups) run by GitHub Actions. |

## Where to find the docs

**App** (`apps/mobile/docs/`)
- [How to run](apps/mobile/docs/how-to-run.md): set up Supabase, run on Chrome or on a phone, tests, common problems.
- [Android APK](apps/mobile/docs/android-apk.md): building, signing and installing the APK.
- [Web app](apps/mobile/docs/web-app.md): the version on Cloudflare Pages and adding it to an iPhone.

**API** (`apps/api/`)
- [README](apps/api/README.md): endpoints, tests and running it against Supabase.
- [Deploy](apps/api/docs/deploy.md): Google Cloud Run setup, deploys and rollback.

**Whole project** (`docs/`)
- [Architecture](docs/architecture.md): how the pieces fit, folders, login and database rules.
- [Workflow](docs/workflow.md): branches, reviewing before a pull request, git cheat sheet.
- [Database migrations](docs/migrations.md): how migrations reach Supabase, adding one.
- [Edge Functions](docs/edge-functions.md): inviting a teacher with a WhatsApp code, deploying functions.
- [Notifications](docs/notifications.md): the owner's daily money summary.
- [Production](docs/production.md): the Supabase project, owner login, free plan limits, weekly backups.
- [Decision records](docs/adr/): why things are the way they are. New ones start from [the template](docs/adr/template.md).
- [Glossary](docs/glossary.md): the terms used in the code and the docs, and their names in the app.
