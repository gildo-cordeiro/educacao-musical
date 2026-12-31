# Architecture

```
Phone / browser (Flutter app)  ──HTTPS──>  Supabase (sign-in only)
          │                                ├─ Auth (password; owners by e-mail or phone, teachers by phone)
          │                                ├─ PostgreSQL (tables, rules, functions)
          │                                └─ Edge Functions (invite-teacher, push-notifications: no longer called, ADR 0049)
          └──HTTPS──>  API (apps/api/, Kotlin)  ──pooler──>  Supabase PostgreSQL
                        checks the Supabase token
```

The app reads and writes only through our API (issue #158), so that Supabase is only the database and the login: the app calls Supabase for the sign-in, sign-up,
password and invite code screens and for the session token, and everything else goes through `apps/mobile/lib/api/`: `lessons_api.dart` (lessons of a period, attendance and report, make-ups, moves and holidays), `calendar_api.dart` (what the calendar draws), `students_api.dart` (list, profile with enrollments, attendance and invoices, form, delete, and marking a lead as enrolled), `fee_readjustment_api.dart` (fee differences, preview and apply of *Reajustar mensalidades*), `catalog_api.dart` (instruments, rooms and plans), `teachers_api.dart`, `leads_api.dart` (list, form, trial result, delete), `schedule_api.dart` (weekly slots and the enrollment save), `enrollments_api.dart` (list, form, delete), `profile_api.dart` (own name, phone, e-mail, password and the reset link) and `billing_api.dart`. Row-level security still runs under the API, which reaches the database as the signed-in user (see [ADR 0004](adr/0004-authorization-with-row-level-security.md)); the direct access of the app's login to the tables goes away at the last step of [ADR 0033](adr/0033-own-api-with-supabase-for-database-and-login.md).
Inviting a teacher ([ADR 0015](adr/0015-teacher-logins-by-invite.md)) and sending the daily notification ([ADR 0030](adr/0030-web-push-daily-summary.md)) need
Supabase's secret key and used to run in Edge Functions; they now run in the API ([ADR 0049](adr/0049-invites-and-daily-summary-in-the-api.md)).

Our own API, in `apps/api/`, took over from that, one module at a time ([ADR 0033](adr/0033-own-api-with-supabase-for-database-and-login.md)):
Supabase stays the database and the login, the app sends its Supabase token to the API (`apps/mobile/lib/api/`), and the API runs each
request's database work as that user, so RLS and the current SQL functions still apply. It already serves billing, enrollments, slots, lessons and more (list in [apps/api/README.md](../apps/api/README.md)), and the app's home screen reads the signed-in user's profile from `GET /profile` and the day's summary from `GET /home` ([ADR 0055](adr/0055-lessons-in-the-api.md), [ADR 0071](adr/0071-app-home-shows-the-day-summary.md)). What is left of the migration is the last step of ADR 0033, dropping the app login's direct access to the tables. It is deployed to Google Cloud Run in São Paulo as a native image once the one-time setup is done ([ADR 0036](adr/0036-api-on-cloud-run-in-sao-paulo.md), [apps/api/docs/deploy.md](../apps/api/docs/deploy.md)). How to run and test it: [apps/api/README.md](../apps/api/README.md).

## Folders

Each application is in `apps/`, with its own docs ([ADR 0038](adr/0038-applications-in-apps-folder.md)). Paths that start with `lib/`, `test/`, `assets/`, `web/`, `android/` or `ios/` are inside `apps/mobile/`.

| Path | What it is |
|------|------------|
| `apps/mobile/` | The Flutter app (Android APK and web app): its code, tests, platform folders, `pubspec.yaml`, `config.example.json` and its docs in `apps/mobile/docs/`. |
| `lib/main.dart` | Starts the app, connects to Supabase, creates the API client (`api`), shows login or home. |
| `lib/utils.dart` | Shared UI helpers: `showError` / `friendlyError` (database, API and network errors in Portuguese: our own `raise exception` messages and the API's `message` pass through, known constraints, SQLSTATE codes and HTTP statuses are translated, anything else gets a generic message and is printed to the debug log), `LoadError` (load failure with a retry button), `emptyToNull`, `whatsAppUri` (wa.me link with Brazil's country code). |
| `lib/formatters.dart` | Brazilian formats and input masks: `formatCurrency`, `shortDateFormat`, `timeFormat`, `toDbDate`, `parseDecimal` (accepts "70,5", "70.5" and "1.500,00"), `formatDecimalInput` ("1.500,00"), `formatPercentInput` ("12,5"), `formatPhone` / `formatStoredPhone` ("(84) 99999-0000"), `formatCpf` ("123.456.789-09"), `formatMoneyDigits`; for `inputFormatters`: `phoneInputFormatters`, `cpfInputFormatters`, `moneyInputFormatters` (typed from the cents), `digitsOnlyFormatters`, `decimalInputFormatter()`, `LoginInputFormatter` (e-mail or phone), `DigitMaskFormatter`. Phones and CPFs are saved as shown (formatted); code that needs digits uses `normalizePhone`. Also `formatDateTime`, `formatDateTime`, `formatMonth` / `monthName` / `addMonths` (months in Portuguese), `weekdayName` (0 = Sunday), `formatDbTime` ("14:00:00" → "14:00"), `formatHourMinute`, `formatSlotTime` ("Segunda 14:00"), `dateOnly`, `weekdayOf` (a date's weekday name), `formatLongDate` ("7 de dezembro de 2026"). |
| `lib/theme.dart` | The app theme (`appTheme`, or `buildTheme(accent)` with the school's accent color, [ADR 0047](adr/0047-school-accent-color.md); the picker's `schoolAccentPresets`), logo colors (`BrandColors`) and `GlowBackground`, which the theme puts behind every page, inside a `SafeArea`, with transparent system bars (`appSystemUiStyle`): dark background with a gold glow, glass cards and fields, gold, white/silver text, Outfit font ([ADR 0012](adr/0012-dark-theme-from-the-logo.md), [ADR 0016](adr/0016-palco-look.md), [ADR 0028](adr/0028-pages-edge-to-edge-with-safe-area.md)). |
| `lib/domain/` | Pure business logic with no UI or database, unit-tested (e.g. `pricing.dart`; `fee_readjustment.dart`: groups the fee differences by plan and fee and picks the starting checkboxes; `phone.dart`: phone normalization and the teacher login `<digits>@tel.invalid`; `text.dart`: `foldAccents` for accent-insensitive search; `invoices.dart`: monthly fees totals, filtering, the WhatsApp reminder text, payment summary and card fee check; `slots.dart`: slot order and free spots; `agenda.dart`: minutes of a PostgreSQL time and a slot's kind label; `calendar.dart`: periods of each calendar view, the entries of a day (lessons and free slots), their side-by-side layout and what a person may do with a lesson; `access.dart`: the role's permissions from the profile; `home.dart`: the `GET /home` answer as types (money totals, attention list, the day's lessons and trial classes), the alert text and the long date of the home header; `lessons.dart`: day labels, lesson times, students and status, when attendance can be marked, make-up labels and whether a make-up can still be moved; `payouts.dart`: payout totals and grouping by teacher; `student_profile.dart`: order and totals on the student profile; `age.dart`: age from the birth date; `profile_name.dart`: whether the profile has a real name or only the e-mail placeholder; `push_prompt.dart`: which notifications card the owner's home shows; `roles.dart`: which role to use (`chooseRole`), its label, and the roles in the profile; `accent.dart`: parsing `#RRGGBB` and lightening or darkening an accent color until it passes AA contrast; `logo.dart`: the type of a logo image from its first bytes and the 256 KB limit). |
| `lib/api/` | The client for our API (ADR 0033): `api_client.dart` sends each request with the Supabase session's access token, renews the token when the session has expired, renews it again and tries once more on 401, times out after 15 seconds, and turns any answer outside 2xx into `ApiException` (status and the API's `message`); network failures stay `ClientException` or `TimeoutException`; `session_token.dart` gives it the token from `supabase_flutter`; `lessons_api.dart` and `lessons_mappers.dart` (lessons of a period, record, make-ups, moves and holidays), `calendar_api.dart` (everything the calendar draws, in parallel), `students_api.dart` and `students_mappers.dart` (students and their profile), `catalog_api.dart` and `catalog_mappers.dart` (instruments, rooms and plans), `teachers_api.dart` and `teachers_mappers.dart` (teachers), `leads_api.dart` and `leads_mappers.dart` (leads), `schedule_api.dart` and `slots_mappers.dart` (weekly slots and the enrollment save), `enrollments_api.dart` and `enrollments_mappers.dart` (enrollments), `profile_api.dart` (own name), `home_api.dart` (the day summary, `GET /home`), `billing_api.dart` and `billing_mappers.dart` (invoices, payments and payouts): the API's answer is turned into the maps the screens already read); `active_role.dart` (`ActiveRole`) keeps the chosen role per login with `shared_preferences` and puts it in `X-Role` on `api`. The address comes from `API_URL` in `config.json`. |
| `lib/push/` | Web Push in the browser (ADR 0030): `web_push.dart` turns notifications on and off and saves the subscription; `browser_push_web.dart` calls the browser, and `browser_push_stub.dart` stands in for it on Android. |
| `lib/screens/` | One screen per file (`login_screen.dart`, `home_screen.dart`, `students_screen.dart`, …); `home_summary.dart` draws the home's day summary. Shared screen widgets live here too (e.g. `delete_button.dart`, `school_logo.dart`, the school's logo or a placeholder, the edit screens' *Excluir* action, and `invite_code_dialog.dart`). |
| `supabase/migrations/` | Database schema in SQL, numbered in the order they must run. Applied to Supabase on merge into `main` ([migrations.md](migrations.md)). |
| `apps/api/` | Our own API in Kotlin with Spring Boot 3 (ADR 0033), one package per business area with controller, service and repository and plain SQL (ADR 0034), on a shared foundation for tokens, the user transaction, errors and DTOs (ADR 0040): token check, running queries as the signed-in user, tests on PostgreSQL in Docker built from `supabase/migrations/`. Its own [README](../apps/api/README.md). |
| `supabase/functions/` | Edge Functions in TypeScript (Deno): `invite-teacher`, `push-notifications` (no longer called by the app, ADR 0049; [notifications.md](notifications.md)). Deployed on merge into `main` ([edge-functions.md](edge-functions.md)). |
| `supabase/tests/` | Database tests (RLS and functions) run on a local PostgreSQL by `run.sh`. A test in `supabase/tests/migrations/` named after a migration (`0022_schools_test.sql`) starts from the migrations before it, loads data in the old shape, runs that migration and checks the data it moved. `access_rules_test.sql` is the access matrix: what each role can read and change; add a case there for a new table or `security definer` function. `teacher_permissions_test.sql`, `teacher_students_permissions_test.sql`, `teacher_enrollments_permissions_test.sql`, `teacher_leads_permissions_test.sql`, `teacher_agenda_permissions_test.sql`, `teacher_slots_permissions_test.sql`, `teacher_finance_permissions_test.sql`, `teacher_catalog_permissions_test.sql` and `teacher_teachers_permissions_test.sql` cover the permission table, the teacher's own payouts functions and the students, enrollments, leads, agenda, slots, finance, catalog and teachers switches (ADRs 0060 to 0069). `delete_rules_test.sql` covers what can be deleted (ADR 0032). `school_isolation_test.sql` checks that two schools can't see, change or link each other's rows and the active role cases (ADR 0042); add a case there for a new table or `security definer` function. |
| `supabase/scripts/` | Helpers for the first automated push: `applied_by_hand.sql` finds migrations run by hand, `mark_applied_by_hand.sh` records them. |
| `supabase/config.toml` | Minimal Supabase CLI config: pushing migrations, and `verify_jwt = false` for `push-notifications` (called with the secret key, ADR 0030). |
| `.github/workflows/` | GitHub Actions: `ci.yml` runs analyze and tests on pull requests (ADR 0025); `api.yml` builds and tests the API, and builds and starts its native image, on pull requests that change `apps/api/` or the migrations (ADRs 0033, 0036); `deploy.yml` puts into production, on merge into `main` and in this order, the migrations, the API on Cloud Run ([apps/api/docs/deploy.md](../apps/api/docs/deploy.md)), then the web app on Cloudflare Pages ([apps/mobile/docs/web-app.md](../apps/mobile/docs/web-app.md)) and the Edge Functions, each only when its files changed (ADR 0048); `supabase-functions.yml` checks Edge Functions on pull requests; `supabase-backup.yml` dumps the database weekly and encrypts it with age ([production.md](production.md#backups)); `android-apk.yml` builds the signed APK when started by hand ([apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md)); `daily-summary.yml` sends the owner's money summary every morning ([notifications.md](notifications.md)). |
| `test/` | Flutter unit and widget tests. |
| `android/`, `ios/` | Platform wrappers generated by Flutter. Rarely edited. |
| `web/` | The web app's page: `index.html` and `manifest.json` (installable on the iPhone), `flutter_bootstrap.js` (registers `sw.js`, CanvasKit served by the site), `sw.js` (shows push notifications, ADR 0030) and icons (ADR 0029). |
| `docs/` | Documentation for the whole project and the ADRs. Each application's own docs are in its `docs/` folder. |

## Login and roles

1. `AuthGate` (in `main.dart`) listens to Supabase auth: no session shows `LoginScreen`, a session shows `HomeScreen`.
2. `HomeScreen` asks the API for the profile (`GET /profile`): the login's active roles in its school (`roles`). With one
   role it shows that role's menu (administrator or teacher); with more, `RolePickerScreen` asks which one to use. The
   choice is remembered on the device per login (`ActiveRole`, `lib/api/active_role.dart`), sent as `X-Role` to the API, and can be changed with **Trocar perfil** on the home screen (ADR 0042).
3. A database trigger creates the `profiles` row when a login is created. The first one becomes `owner`;
   migration 0020 makes the school owner's phone login an owner too (ADR 0031). While there is only one school, the same
   trigger adds the login to it in `user_roles` with that role; linking a login to a teacher gives it the teacher role in the
   teacher's school (ADR 0039, ADR 0041).
   Its `name` comes from the login's metadata (teachers: the name on the invite) or, if there is none, the part of the
   e-mail before `@` (the owner). `HomeScreen` treats that e-mail prefix as "no name yet" (`greetingName`) and asks
   **Informe seu nome** instead of greeting the user by their login. Anyone can change their own name (`EditNameDialog`, `PUT /profile/name`
   through `profile_api.dart`, [ADR 0055](adr/0055-lessons-in-the-api.md)); this does not change the teacher's row in `teachers`.
4. The password fields can show what was typed (`PasswordField`). **Esqueci a senha** (`ForgotPasswordScreen`, and the site's page)
   takes an e-mail or a phone and asks the API for a link (`POST /password-reset/request`), which e-mails the person's one
   e-mail through Brevo and opens the site's **Criar nova senha** page, from the app too ([ADR 0072](adr/0072-password-recovery-by-e-mail-link.md)).
   **Meu perfil** (`ProfileScreen`, the site's `/perfil`) changes name, phone, e-mail and password, and a notice on the home asks
   phone logins to add an e-mail. A person with no e-mail asks an administrator for a code (**Gerar código para nova senha**,
   [edge-functions.md](edge-functions.md)). Setup: [production.md](production.md), [apps/api/docs/deploy.md](../apps/api/docs/deploy.md).
5. Teacher logins are created by invite from the teacher's form ([edge-functions.md](edge-functions.md)): the owner sends
   a one-time code by WhatsApp (`InviteCodeDialog`), the teacher types it in `AcceptInviteScreen`, and while the user's
   metadata has `needs_password`, `AuthGate` shows `SetPasswordScreen` instead of `HomeScreen`.

## Data model (main tables)

Every school's data is in the same database ([ADR 0039](adr/0039-schools-in-one-database.md), migration 0022): `schools`
has one row per school, and every business table below has a required `school_id`. `user_roles` gives each login
its roles in its one school, one row per role, with `left_at` once a role ends (ADR 0041, migration 0023). A login belongs to one school, and the school always keeps an active administrator (`owner`). Access comes from `user_roles` and the active role (`active_role()`, ADR 0042), not from `profiles.role`; changing `profiles.role` still ends the old role in `user_roles` and starts the new one. The app never sends `school_id`:
the trigger `set_school_id` fills it from the caller's school (`current_school_id()`), or from the row it belongs to
(invoice from enrollment, payout from invoice, lesson from teacher, attendance from lesson, `teacher_instruments` and
`enrollment_slots` from their teacher or enrollment), and refuses to change it. The trigger `verify_same_school` refuses a
row that points to another school's row; a new table or foreign key between two school tables needs its own
`create trigger verify_same_school before insert or update of school_id, <columns> on <table> for each row execute function verify_same_school('<column>', '<table it points to>', ...)`,
and its policies filter by `school_id = (select current_school_id())` and check the role with `is_owner()` or `my_teacher_id()`. Educação Musical is the only school so far.

`students` → `enrollments` (one per student and instrument: teacher, plan, monthly fee, due day)
→ `enrollment_slots` → `slots` (weekly slot: teacher, room, weekday, start time, individual or group with N spots, active)
→ `lessons` (one class on a date: teacher, room and time copied from the slot, status, the teacher's report; `makeup_for_id` and `moved_from_id` link a make-up or a moved lesson to the lesson it replaces)
→ `attendance` (the lesson's students, with their attendance once marked). `holidays` lists the dates the owner marked as holidays.

`enrollments` → `invoices` (monthly fees) → `payouts` (teacher's share).

`teacher_permissions` (school, permission key, enabled) holds what the administrator allowed or refused to the school's teachers; a missing row means the default in the API's `Permission` enum ([ADR 0060](adr/0060-teacher-permissions.md), [ADR 0061](adr/0061-teacher-permissions-through-rls.md), [ADR 0062](adr/0062-teacher-enrollment-permissions.md), [ADR 0063](adr/0063-teacher-lead-permissions.md), [ADR 0064](adr/0064-teacher-agenda-permissions.md), [ADR 0065](adr/0065-teacher-slot-permissions.md), [ADR 0066](adr/0066-teacher-finance-permissions.md), [ADR 0067](adr/0067-teacher-school-permissions.md), [ADR 0068](adr/0068-teacher-teachers-permissions.md), [ADR 0069](adr/0069-catalog-owner-only.md)). The API checks it with `sql.permissions.require(...)` after the role check, and the SQL functions of a teacher's own payouts with `teacher_allowed(...)`.

When creating an enrollment, the app suggests `monthly_fee` from the plan: `drums_price` if the
instrument's `price_tier` is `drums`, otherwise `standard_price` (`suggestedMonthlyFee` in
`lib/domain/pricing.dart`). The owner can change it, and it must be above zero. Later changes to plan
prices don't affect saved enrollments by themselves; editing the fee on an enrollment updates its open invoices from
the current month on. The owner applies a new plan price with *Reajustar mensalidades* (`GET /enrollments/fee-differences`,
`POST /enrollments/fee-readjustment[/preview]`, `FeeReadjustmentService`), choosing the enrollments and a start month
(the current or the next); paid invoices and earlier months never change ([ADR 0073](adr/0073-readjusting-enrollment-fees-when-a-plan-price-changes.md)). The due day starts as the day the student began; if the owner changes the start date,
the due day follows it, unless the owner already picked a different day.

The owner creates weekly slots in the calendar of *Aulas e agenda* on the site (teacher, room, weekday, start time, individual or group with N spots; [ADR 0057](adr/0057-agenda-calendar-replaces-slots-screen.md)), and a teacher the administrator allowed with `slots_manage` does it for their own slots only ([ADR 0065](adr/0065-teacher-slot-permissions.md)), and in the calendar of the Flutter app ([ADR 0070](adr/0070-app-calendar-replaces-agenda-and-lessons-screens.md)),
and picks one per class of the plan in the enrollment form, or creates one there. The form saves through
`POST /enrollments` (`EnrollmentService`), which writes the enrollment and its slots together ([ADR 0017](adr/0017-weekly-slots-saved-with-the-enrollment.md), [ADR 0050](adr/0050-enrollments-slots-and-lessons-in-the-api.md)).
Slot ordering and free-spot counting are in `lib/domain/slots.dart`.

Lessons are created from the slots when a day is opened (the calendar *Aulas e agenda*, *Minha agenda* for teachers, and the home screen,
through `GET /home`), by `GET /lessons`, which creates the missing ones before it answers ([ADR 0021](adr/0021-lessons-generated-when-a-day-is-opened.md), replaced by [ADR 0050](adr/0050-enrollments-slots-and-lessons-in-the-api.md)). The owner can cancel a lesson
or mark the day as a holiday, when its lessons count as given. Tapping a lesson opens *Registro da aula*
(`lesson_record_screen.dart`), where the teacher, or the owner, marks each student's attendance with a note and writes the report;
`PUT /lessons/{id}/record` saves it all at once ([ADR 0022](adr/0022-attendance-and-report-saved-together.md)).
Under a saved "Falta com reposição" the screen offers *Agendar reposição* (`makeup_form_screen.dart`: date, time, room), then
shows the make-up with *Remarcar* and *Desmarcar* until something is recorded on it. The make-up is a lesson of its own on that day, labelled "Reposição da aula de …" ([ADR 0023](adr/0023-make-up-lessons-linked-to-the-absence.md)).

In the Flutter app, *Aulas e agenda* (*Minha agenda* for a teacher) is the same calendar as the site, in the app's theme: Dia is a time grid, Semana a list per day, Mês a month grid with the day's list, and Lista the day's lessons with their state ([ADR 0070](adr/0070-app-calendar-replaces-agenda-and-lessons-screens.md)). Tapping a lesson opens a sheet with *Registrar aula*, *Mover só esta*, *Cancelar só esta* and *Editar horário fixo*; the "+" button creates a slot. The buttons follow the `permissions` of `GET /profile` (`Access`), so a teacher sees only what the administrator allowed and only their own lessons and slots unless `agenda_view_others` is on ([ADR 0064](adr/0064-teacher-agenda-permissions.md)). The pure rules are in `lib/domain/calendar.dart`. The slot form (*Novo horário* and *Editar horário*) has the lesson's duration (30 to 120 minutes, in the API 15 to 480); a slot with students keeps its teacher and stays active until they leave the enrollments.
On the site, *Aulas e agenda* is a calendar (Dia, Semana, Mês and Lista) that also creates and edits slots (the owner for any teacher, a teacher with `slots_manage` for their own slots, [ADR 0065](adr/0065-teacher-slot-permissions.md); [ADR 0057](adr/0057-agenda-calendar-replaces-slots-screen.md)); the lesson card offers *Mover só esta aula* for one day only ([ADR 0059](adr/0059-move-a-single-lesson.md)).

Also: `profiles` (app users), `guardians`, `leads` (prospects and trial classes), `teachers`,
`teacher_instruments`, `instruments`, `rooms`, `plans`.
Each plan has two prices, `drums_price` and `standard_price`; an instrument's `price_tier`
(`drums` or `standard`) says which one applies.

Tapping a student opens the student profile (*Ficha do aluno*, `student_profile_screen.dart`, issue #16): contact, guardian,
special needs, enrollments (active and ended), attendance with the lesson reports and, for the owner only, monthly fees.
The owner edits the student from the pencil on the profile. RLS decides which rows a teacher sees: only students with
an active enrollment with them, only their own enrollments and lessons, and no invoices (unless the administrator releases `invoices_view` and they come through `teacher_invoices`, ADR 0066). A teacher whose enrollment
with the student ended no longer sees the student or guardian (so not the special needs, LGPD); their past enrollment
and attendance rows stay readable. The screen reads through the API (`loadStudentRecords` in `students_api.dart`): a teacher gets no enrollment fee and no guardian CPF,
and the Flutter screen doesn't call `GET /students/{id}/invoices`, which a teacher gets only with `invoices_view` (the site does, ADR 0066). A teacher's own token can still read
`enrollments.monthly_fee` and `guardians.cpf` straight from the database through RLS, which goes against
[ADR 0004](adr/0004-authorization-with-row-level-security.md); tracked in issue #62.
Attendance not marked yet (null status) is left out of the history (the API returns the last 400 lessons), and each lesson shows its own teacher and whether it is a make-up.

## Rules enforced by the database

See [ADR 0005](adr/0005-business-rules-in-the-database.md).
Rules in SQL functions and triggers move to the API one module at a time ([ADR 0033](adr/0033-own-api-with-supabase-for-database-and-login.md));
check constraints move with them (ADR 0034); foreign keys, unique indexes and exclusion constraints stay here for good.
RLS stays until the last step of ADR 0033, when authorization moves to the API ([ADR 0035](adr/0035-authorization-in-the-api.md)).

- **Deleting** ([ADR 0032](adr/0032-delete-only-without-history.md), migration 0021): only the owner deletes (RLS).
  `block_enrollment_delete` refuses an enrollment with a paid invoice or a payout; `block_student_delete` refuses a
  student with a paid invoice, a payout, a marked attendance, or a lead pointing to them; `block_teacher_delete` refuses
  a teacher with a login. A deleted student's guardian goes too when no other student has them (`delete_orphan_guardian`).
  Deleting a slot first removes its untouched lessons and refuses a slot with students (`SlotService`, ADR 0050). Anything else in use is refused by its foreign key, and the app shows the screen's
  own message (`lib/screens/delete_button.dart`). A new table that references `students` or `enrollments` with
  `on delete cascade` must be checked against these triggers.
- **Notifications** (ADR 0030, migrations 0019 and 0024): `push_subscriptions` has one row per browser, read only by its own login and written through `save_push_subscription` / `delete_push_subscription`. `push_keys` and `daily_summary_runs` have no policies: only the secret key reads them. `daily_notifications()` runs only for the secret key, opens the month with `generate_invoices`, and hands out at most one summary a day per school (`daily_summary_runs` by school and day), to that school's active administrators, once one has a phone saved (ADR 0042).
- **Monthly fee above zero**: check constraint `enrollments_monthly_fee_positive`.
- **Instruments, rooms and plans** (owner edits them under *Instrumentos, salas e planos*): names can't be
  blank (`*_name_not_blank`) or repeat within a school, ignoring upper/lower case and spaces (`*_name_unique` indexes);
  plan prices must be above zero (`plans_prices_positive`). Plan prices are only a starting point: each enrollment keeps its own
  `monthly_fee` and each invoice its own `amount`, so changing a price alone never alters existing ones; the owner applies it with *Reajustar mensalidades* (ADR 0073).
  The owner can delete one from its edit screen; one still in use is refused by its foreign keys (ADR 0032).
- **No double booking**: the same room or teacher cannot have overlapping active weekly slots
  (`slots_room_conflict`, `slots_teacher_conflict`).
- **Slots and enrollments** ([ADR 0017](adr/0017-weekly-slots-saved-with-the-enrollment.md), migration 0009):
  - An active enrollment has exactly as many slots as its plan's classes per week (`EnrollmentService`).
  - A slot is individual with 1 spot or a group with 2 or more (`slots_capacity_matches_kind`); only active enrollments take a spot.
  - The slot must be the enrollment's teacher's, active, not full, and not clash with another class of the same student
    (`EnrollmentService`, with `SlotRules.overlaps` for the clash, ADR 0050).
  - A slot with students can't change teacher, be deactivated, drop below its students or be deleted (`SlotService`, ADR 0050).
  - Changing an enrollment's teacher, student or status re-checks the slots it keeps, so an ended enrollment can't be
    reactivated into a slot that filled up meanwhile (`EnrollmentService` checks the slots on every save, ADR 0050).
- **Invoices** ([ADR 0010](adr/0010-invoice-generation-on-demand.md), migration 0004):
  - `POST /invoices/generate?month=2027-01` (API, `InvoiceService.generate`, [ADR 0044](adr/0044-billing-in-the-api.md))
    creates that month's invoices for active enrollments. It is idempotent, and the monthly fees screen
    (`lib/screens/invoices_screen.dart`) calls it each time the owner opens a month. Only the owner can call it.
    `generate_invoices` stays in SQL only for `daily_notifications()`, which has no login.
  - Billing never starts before the month the enrollment was registered (`enrollments.created_at`), so
    back-dated enrollments (students already at the school) start in the current month.
  - A new active enrollment gets its first invoice right away, at the full monthly fee (no proration)
    (trigger `trg_create_first_invoice`). It is never overdue the moment it is saved.
  - Due dates come from `invoice_due_date`: the due day, or the month's last day if it doesn't exist
    (31 in February); the first invoice never falls due before the start date.
  - Editing an enrollment (trigger `trg_sync_open_invoices`) updates its open invoices from the current month on:
    new fee and due day; a later start date drops open invoices before it; ending removes open invoices
    from the current month on; reactivating creates the current month's invoice. Paid and past invoices keep their values.
  - *Reajustar mensalidades* ([ADR 0073](adr/0073-readjusting-enrollment-fees-when-a-plan-price-changes.md)) sets the plan's price on the chosen
    enrollments and relies on `trg_sync_open_invoices`, which moves open invoices from the current month on (and drops open ones before the
    first billing month). The API puts the open invoices before the start month back, re-creating any the trigger dropped, and sets the
    amount of the open ones from the start month on itself.
- **Lessons** ([ADR 0021](adr/0021-lessons-generated-when-a-day-is-opened.md), migration 0013):
  - `POST /lessons/generate?date=2026-12-07` (`LessonService`) creates the day's lessons for active slots with students on that date, with those students as
    unmarked `attendance` rows. It is idempotent; from today on (`school_today()`, Brazil's date) it also adds students who joined,
    removes unmarked ones who left and drops lessons left empty. Past days keep their students.
  - Moving a slot (day, time, length, room, teacher) or deactivating it deletes its upcoming untouched lessons (`SlotService` through `LessonRepository`, ADR 0050),
    which the next opening recreates.
  - A teacher reads and updates only their own lessons and attendance, and can't change the day, time or room of a lesson (`trg_check_lesson_change`).
    They cancel or restore their own lessons only with `lessons_cancel` (never one that was moved), and read other teachers' lessons, attendance and slots only
    with `agenda_view_others`, without the report and notes ([ADR 0064](adr/0064-teacher-agenda-permissions.md)). Only the owner marks `holidays`.
    Moving one lesson is the API's job ([ADR 0059](adr/0059-move-a-single-lesson.md)).
- **Attendance and reports** ([ADR 0022](adr/0022-attendance-and-report-saved-together.md), migration 0015):
  - `save_lesson_record(lesson, report, attendance)` (security invoker, so RLS applies) saves the report and each student's
    `status` and `note` (a note only with a mark); the lesson becomes `held` once every student is marked, while `cancelled`
    stays as it is. A student who isn't in the lesson is refused.
  - `trg_check_attendance_change`: only the owner moves an attendance row to another student or lesson (teachers can't insert them
    either), and attendance is marked only from the lesson's day on, never on a cancelled lesson or a holiday.
- **Moving one lesson** ([ADR 0059](adr/0059-move-a-single-lesson.md), migration 0032): `POST /lessons/{id}/move` cancels the lesson's day and creates a lesson with no
  slot (`moved_from_id` = the original) with the same teacher, length and students on the new day, time and room; `DELETE /lessons/{id}/move` undoes it. The owner or the lesson's
  teacher; nothing recorded, not in the past, not on a holiday, nothing busy (teacher, student, room).
- **Make-up lessons** ([ADR 0023](adr/0023-make-up-lessons-linked-to-the-absence.md), migration 0018):
  - `schedule_makeup(lesson, student, date, start, room)` creates, or moves, the make-up of a saved `absent_makeup`: a lesson with no
    slot, `makeup_for_id` = the missed lesson, the same teacher and length, and that one student. Only the missed lesson's teacher
    or the owner; not in the past or before the missed lesson ends, not on a holiday, not when the teacher, student or room is
    taken (`lesson_time_taken` checks the day's lessons and the weekly slots).
  - `unschedule_makeup(lesson, student)` deletes it; both refuse once the make-up has a mark or a report. An absence with a live
    make-up keeps its `absent_makeup` (`trg_check_makeup_absence`); a cancelled make-up doesn't count.
- **Payments** (migration 0012; the API since migration 0026, ADR 0044): the owner records a payment from the monthly fees
  screen with `POST /invoices/{id}/payment` (`InvoiceService.recordPayment`): date (not in the future), Pix, cash or card, and the card
  machine fee in reais, only for card and below the amount (`invoices_card_fee_valid`). A paid invoice always
  has a date and method (`invoices_paid_details`). `DELETE /invoices/{id}/payment` reopens it.
  Only open invoices can be paid and only paid ones undone; to fix a payment, undo it and record it again.
- **Payouts** (migration 0014 for paying them): marking an invoice as paid creates the teacher's payout (50% by default); undoing the invoice payment removes the payout if it has not been paid to the teacher. A paid payout is kept, and the undo answers `payoutKept: true` so the screen can explain this.
  The payouts screen (`lib/screens/payouts_screen.dart`) lists them by the month of the fee they come from,
  grouped by teacher with their Pix key. The owner pays one or all of a teacher's pending payouts with a date
  (`POST /payouts/paid`, never in the future) and can undo it (`DELETE /payouts/{id}/payment`; the payout goes away if its
  invoice is no longer paid). A teacher with `payouts_view_others` sees the same screen on the site as one total per teacher, without Pix key or payment actions ([ADR 0066](adr/0066-teacher-finance-permissions.md)). A paid payout always has `paid_on` (constraint `payouts_paid_on_matches_status`).
  The amount is a share of the full fee, before any card fee (open question in issue #24).
- **Overdue** is not stored: the `invoices_with_status` view computes `paid`, `overdue` (unpaid, past the due date),
  `due_soon` (unpaid, due within 5 days) or `open`. The monthly fees screen filters by these and offers a WhatsApp
  reminder for `overdue` and `due_soon`, sent to the student's phone, or the guardian's when the student has none.
- **Leads**: a lead can only be `enrolled` once linked to a student. A teacher sees only the leads
  whose trial class is theirs. By default they can change only the result (attended, gave up); with the `leads_manage` switch they also
  register, edit and convert their own leads, and the `protect_lead_for_teachers` trigger enforces it in the database
  ([ADR 0011](adr/0011-teachers-record-only-the-trial-result.md), [ADR 0063](adr/0063-teacher-lead-permissions.md)).
- **Access**: the owner sees everything in their school; a teacher sees by default only their own students, slots, classes and attendance (the administrator can open the agenda of the others, ADR 0064; their names come from `teacher_name_of()`), only their own row in `teachers`, and nothing financial ([ADR 0009](adr/0009-teachers-read-only-their-own-row.md)).
  Teachers read enrollments and guardians only through the views `teacher_enrollments` and `teacher_guardians`,
  which leave out the monthly fee and the CPF ([ADR 0024](adr/0024-teacher-views-without-fee-and-cpf.md), migration 0017).
  Nobody updates `profiles` directly (a teacher could change their own role); users change only their own name, through `PUT /profile/name` (the API writes only the caller's row).
  A login reads its own `user_roles` rows and its school; nobody writes either directly (roles come from the
  login trigger, `link_teacher_login`, `save_teacher` and changes to `profiles.role`). The roles and what each may do are in [ADR 0041](adr/0041-school-roles.md). Every policy and `security definer` function acts only on the caller's school, with the caller's active role only ([ADR 0042](adr/0042-active-role-and-school-isolation.md), migration 0024); `school_isolation_test.sql` checks it with two schools.
  Anonymous callers (publishable key only) read and change nothing. Views use `security_invoker`, so RLS applies through them, except those two teacher views.
  `security definer` functions skip RLS: each one checks the caller and is revoked from `anon`; helpers used only by triggers
  (e.g. `ensure_first_invoice`, migration 0011) are revoked from `public, anon, authenticated`. `access_rules_test.sql` enforces this (issue #19).
