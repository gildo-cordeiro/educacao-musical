# Glossary

Terms used in the code and the docs, and their names in the app.

| Term | Meaning |
|------|---------|
| Branch | A separate line of work in git. Each task gets its own branch. |
| Commit | A saved snapshot of changes, with a message. |
| Pull request (PR) | A request to merge a branch into `main`, where changes are reviewed. |
| APK | The Android app file, installed directly on a phone without the Play Store. |
| GitHub Actions | Scripts GitHub runs on its servers (APK build, web app, migrations). |
| Artifact | A file a GitHub Actions run saves. In a public repository anyone with a GitHub account can download it. |
| age | A small file-encryption tool: the public key encrypts, only the private key opens (backups, ADR 0053). |
| Cloudflare Pages | Free host where the web app is published (ADR 0029). |
| Active role | *Perfil* in the app (**Trocar perfil**): the role a login is using now, administrator (`owner`) or teacher, sent as `X-Role` and read in SQL by `active_role()` (ADR 0042). Not the same as `profiles`, the login's name row. |
| Cloud Run | Google's service that runs the API and charges per request; it stops when nobody calls it (ADR 0036). |
| Supabase | Hosted PostgreSQL database plus login, used as the app's backend. |
| RLS (Row Level Security) | Database rules that decide which rows each logged-in user can see or change. |
| Migration | A SQL file in `supabase/migrations/` that creates or changes the database. |
| Web Push / service worker | How a browser receives notifications: `apps/mobile/web/sw.js` is the small script that shows them, even with the app closed. VAPID keys sign each notification (ADR 0030). |
| Edge Function | Small server code that runs on Supabase (`supabase/functions/`), for what the app can't do itself, such as inviting a teacher or sending notifications. |
| Owner / Teacher | The two staff roles (administrador / professor in the app; `owner` was called dono before ADR 0041). A login may hold both and uses one at a time, its active role. |
| School / User role | Escola in the app (`schools`). Its `cnpj` (renamed from `tax_id` in migration 0027) is the school's CNPJ, required for new schools (ADR 0045). `user_roles` gives a login its roles in its one school, one row per role, ended with `left_at` (ADR 0041); every business table has a `school_id` (ADR 0039). |
| Instrument / Room / Plan | Instrumento / sala / plano in the app. A plan's "preço de bateria" and "preço padrão" are `drums_price` and `standard_price`; the instrument's `price_tier` picks one. |
| Fee readjustment | *Reajustar mensalidades* in the app and site: applies a plan's current price to the `monthly_fee` of active enrollments and to their open invoices from a start month on. Paid and earlier invoices stay (ADR 0073). |
| Lesson / Holiday | Aula / feriado in the app (`lessons`, `holidays`). A lesson's `status` is `scheduled`, `held` (Dada) or `cancelled` (Cancelada) (`makeup` is unused); on a holiday it shows "Feriado" and counts as given. |
| Make-up lesson | Reposição in the app: a lesson with `makeup_for_id` set to the missed lesson, for one student (ADR 0023). |
| Teacher permission | Permissão do professor: one of the 25 switches in the administrator's *Permissões dos professores* screen; it decides which screens, buttons and API actions a teacher gets (ADR 0060). |
| Moved lesson | Aula movida on the site: one lesson changed to another day, time or room without touching its weekly slot; the old day stays cancelled and the new lesson has `moved_from_id` (ADR 0059). |
| Attendance / Report | Presença / relatório da aula in the app (`attendance`, `lessons.report`). An attendance `status` is `present` (Presente), `absent` (Falta) or `absent_makeup` (Falta com reposição), with an optional `note` (Observação). |
| Brevo | E-mail service the API calls to send the password and e-mail confirmation links; free plan of 300 e-mails a day ([ADR 0072](adr/0072-password-recovery-by-e-mail-link.md)). |
| Contact e-mail | The one e-mail of a phone login (`profile_emails`), confirmed by a link; the password link goes there. |
