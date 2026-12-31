# Music school API

Our own server (Kotlin, Spring Boot 3), why it exists and how logic moves into it: [ADR 0033](../../docs/adr/0033-own-api-with-supabase-for-database-and-login.md).
Supabase stays the database and the login: the API checks the Supabase access token the app already has,
and runs each request's database work as that user, so RLS and the SQL functions still apply.

## Endpoints

| Method and path | Login | What it does |
|-----------------|-------|--------------|
| `GET /actuator/health` | no | `{"status":"UP"}` when the API is running. It doesn't check the database. |
| `GET /profile` | yes | The signed-in user's `id` and `name` (from `profiles`, through RLS), their active roles in their school (`roles`, from `user_roles`), the keys of what the active role may do (`permissions`, ADR 0060) and, for a teacher, their `teacherId` (ADR 0062), the active role (`role`: the `X-Role` header's if the login holds it, otherwise its only role, otherwise null) and their school (`schoolId`, `schoolName`, `accentColor`, from `current_school_id()`; null when the login has no active role in a school, ADR 0041); 404 if the login has no profile. It never refuses a role the login doesn't hold (an unknown value still gets 400), because the app calls it to choose one. The app's home screen loads the profile from here. |
| `GET /me` | yes | The old path of `GET /profile`, same answer, kept for app versions already installed (below). |
| `PUT /profile/name` | yes | `{"name": "..."}` changes the caller's own name (trimmed, 1 to 60 letters, else 400 with the app's messages) and answers the updated profile. A login has no update policy on `profiles` (it would also let a teacher change their role), so the write goes through `ServiceDatabase.run` after reading the caller's profile as the user, and only touches the caller's own row (ADR 0045). 404 for a login without a profile. |
| `POST /password-reset/request`, `POST /password-reset/confirm` | no token | `{"login": "..."}` (an e-mail or a phone) always answers 202 with no body, whether or not the login has an e-mail, and e-mails a link valid for 1 hour (1 minute between links per account, 10 requests an hour per IP and 5 an hour per login, 429 over it; the answer never comes before 1.5 seconds); 400 only when the login is neither an e-mail nor a phone. `{"token", "password"}` (6 to 72 characters) sets the new password, ends all the person's sessions and answers 204; 400 with "Este link venceu ou já foi usado" for a wrong, used or old token. ADR 0072. |
| `GET /profile/email`, `PUT /profile/phone`, `PUT /profile/email`, `POST /profile/email/confirm` | the first three: any signed-in user; the last: no token | `GET` answers `{email, confirmed, viaPhone}` (the person's one e-mail: the login itself for an e-mail login). `PUT /profile/phone` `{phone, currentPassword}` answers 204 and changes a phone login (400 if the number is invalid, if the login is an e-mail or for a wrong password, 409 if another login has it) and keeps `teachers.phone` in step. `PUT /profile/email` `{email, currentPassword}` answers 202 and e-mails a link to the new address: a phone login keeps it as its contact e-mail after the link, an e-mail login changes its login after it; 409 if the address is already a login, 429 within a minute of the last link, 503 when the API has no Brevo key or sender. `POST /profile/email/confirm` `{token}` answers 204. 10 changes an hour per user. |
| `POST /schools` | yes, no school needed | Creates a school (`name` and `cnpj`, a valid CNPJ with or without the mask, stored as 14 digits) and makes the caller its administrator ([ADR 0045](../../docs/adr/0045-creating-a-school.md)); 201 with `id` and `name`. 409 if the login already has a role in a school, 400 if the name is blank or the CNPJ is missing or invalid, 409 if another school has the CNPJ. |
| `GET /school`, `PUT /school`, `PUT /school/profile` | `PUT /school`: administrator only (403 for teachers). `GET /school` and `PUT /school/profile` (`name`, `city`, `phone`, `accentColor` only): administrator, or teacher with `school_edit`, who gets no CNPJ and no Pix key and a default payout of 0 (ADR 0067) | The caller's school settings: `name`, `cnpj` (14 digits, required and valid on save, 409 if another school has it), `city`, `phone` (10 or 11 digits with area code), `pixKey` and `defaultPayoutPercentage` (0 to 100, the starting value for new teachers) and `accentColor` (`#RRGGBB`, optional; the app's highlight color, [ADR 0047](../../docs/adr/0047-school-accent-color.md)). The write uses `ServiceDatabase.run` because RLS lets no login update `schools`, and it only touches the caller's own school ([ADR 0045](../../docs/adr/0045-creating-a-school.md)). |
| `GET /school/logo`, `PUT /school/logo`, `DELETE /school/logo` | read: any role in the school; write and delete: administrator or teacher with `school_edit` (403 otherwise) | The school's logo, stored in `schools.logo` (`bytea`) with its `logo_content_type` ([ADR 0046](../../docs/adr/0046-neutral-brand-and-school-logo.md)). `GET` answers the image, or 204 when the school has none; the app reads it with the user's token, so it can't be an `<img>` link. `PUT` takes the image itself as the body (`Content-Type` PNG, JPEG or WebP, checked against the file's first bytes; up to 256 KB; 400 with a message otherwise) and answers 204. Writes use `ServiceDatabase.run`, like `PUT /school`. |
| `POST /teachers/{id}/invite` | administrator only | Creates (or reuses) the login for the teacher's phone, links it to the teacher and answers `code` (one-time, to send by WhatsApp) and `phoneChanged`; body `email` (the `<digits>@tel.invalid` login) and optional `reset`. 404 for a teacher of another school, 409 if the phone is another teacher's login ([ADR 0049](../../docs/adr/0049-invites-and-daily-summary-in-the-api.md)). |
| `GET /push/public-key`, `PUT /push/subscription`, `DELETE /push/subscription?endpoint=` | any login | The Web Push key the browser subscribes with (created on first use), and saving or removing the caller's browser. |
| `POST /jobs/daily-summary` | no token; header `X-Job-Token` | Creates the month's missing invoices and today's lessons, then sends each school's administrators their money summary plus the day's lessons and trial classes, and each teacher (who is not an administrator) only their own lessons and trial classes of the day. 403 with a wrong token, 503 when the API has no `JOBS_TOKEN`. Called every morning by the **Daily summary** workflow. |
| `GET /invoices?month=2027-03` | owner; teacher with `invoices_view` (only invoices of their own students, with `cardFee` 0 and `schoolNet` null, ADR 0066) | The month's invoices with `status` (`paid`, `overdue`, `due_soon`, `open`, computed from the due date), student, guardian and instrument. |
| `GET /students/{id}/invoices` | owner; teacher with `invoices_view` (an empty list for a student of another teacher) | Every invoice of the student, newest month first, in the same shape as `GET /invoices`. A teacher without the switch gets 403. |
| `POST /invoices/generate?month=2027-03` | owner | Creates the month's missing invoices for active enrollments (`created`). Repeatable. |
| `POST /invoices/{id}/payment` | owner | Records a payment (`paidOn`, `method` pix/cash/card, `cardFee`); 204. 409 if already paid. |
| `DELETE /invoices/{id}/payment` | owner | Reopens a paid invoice; answers `payoutKept` (the teacher was already paid). |
| `GET /payouts?month=2027-03` | owner; teacher with `payouts_view_others` (no Pix key; one total per teacher and status, with a negative `id` and `studentName` "N repasses", never per student, ADR 0066) | The month's payouts, by the month of their invoice. |
| `POST /payouts/paid` | owner | Marks payouts as paid on a date (`ids`, `paidOn`); answers `marked`. |
| `DELETE /payouts/{id}/payment` | owner | Puts a paid payout back to pending (removed if its invoice is unpaid); 204. |
| `GET /payouts/mine?month=2027-03` | teacher | The teacher's own payouts of the month: `received`, `toReceive` with their counts and `groups` (`status` paid or pending, `paidOn`, `payouts`, `total`). `details` (one line per student) only when the administrator released `payouts_per_student`; otherwise null. Needs `own_payouts`; an administrator gets 403. |
| `GET /permissions/teachers` | owner | The 25 actions a teacher may be given, each with `key`, `group`, `enabled` and `available` ([ADR 0060](../../docs/adr/0060-teacher-permissions.md)). |
| `PUT /permissions/teachers/{key}` | owner | Turns one action on or off for the school's teachers (`enabled`); answers the whole list. 400 for an unknown key or one that is not available yet. |
| `GET /teachers` | owner; teacher with `teachers_manage` (no `pixKey`, `payoutPercentage` 0, no login email, ADR 0068) | Lists the school's teachers with `phone`, `pixKey`, `payoutPercentage`, `active`, `hasLogin` (already has a login), `loginEmail` (the login's e-mail, read with `teacher_emails()`), `invitePending` (the teacher hasn't set a password yet) and their `instruments`. |
| `GET /instruments`, `GET /rooms`, `GET /plans` | any role | Lists the school's instruments (`priceTier`), rooms and plans (`classesPerWeek`, `drumsPrice`, `standardPrice`). |
| `POST /teachers`, `PUT /teachers/{id}`, `DELETE /teachers/{id}` | owner; teacher with `teachers_manage` (never sets the pay or the Pix key: a new teacher gets the school's default payout, ADR 0068) | Saves a teacher (`name`, `phone`, `pixKey`, `payoutPercentage` 0 to 100, `active`, `instrumentIds` of the school's instruments, replaced as a whole on `PUT`); `POST` answers 201 and `PUT` 200, both with `id`; `DELETE` answers 204. 404 for a teacher of another school, 400 for an instrument of another school, 409 when the teacher still has slots or enrollments. |
| `POST`, `PUT /{id}` and `DELETE /{id}` on `/instruments`, `/rooms` and `/plans` | owner only (403 for teachers, ADR 0069) | Saves an instrument (`name`, `priceTier` drums or standard), a room (`name`) or a plan (`name`, `classesPerWeek` 1 to 7, `drumsPrice` and `standardPrice` above zero); same status codes as teachers. Names are unique per school regardless of case (409). A price change only affects new enrollments. |
| `GET /slots` | any role | Lists the caller's school's weekly slots (teachers get only their own, or all with `agenda_view_others`, ADR 0064) with `teacherName`, `roomName`, `weekday`, `startTime`, `durationMin`, `kind`, `capacity`, `active` and the `students` booked in the active enrollments (`enrollmentId`, `studentId`, `studentName`, `instrumentName`). |
| `POST /slots`, `PUT /slots/{id}`, `DELETE /slots/{id}` | owner, teacher with `slots_manage` (own slots only: `teacherId` is forced to their own and another teacher's slot is 404, ADR 0065) | Saves a weekly slot (`teacherId`, `roomId`, `weekday` 0-6, `startTime`, optional `durationMin`, `kind` individual/group, `capacity`, `active`); 201 or 200 with `id`, 204 on delete. A slot with students keeps its teacher, stays active and keeps enough spots (422); a busy room or teacher is 409. Moving it drops its untouched upcoming lessons ([ADR 0050](../../docs/adr/0050-enrollments-slots-and-lessons-in-the-api.md)). |
| `GET /enrollments?studentId=` | any role | Lists enrollments with student, instrument, teacher, plan, `startDate`, `dueDay`, `status` and their weekly `slots`. The owner gets `monthlyFee` and every status; a teacher gets only the active enrollments of their students, with `monthlyFee` null (read through `teacher_enrollments`, ADR 0024). `studentId` is optional. |
| `DELETE /enrollments/{id}` | owner | Deletes an enrollment made by mistake (204; its slot links go with it). The database refuses one with a paid invoice or payout (422, `Encerre a matrícula`), as it does in the app (ADR 0032). 404 for another school's enrollment. |
| `POST /enrollments`, `PUT /enrollments/{id}` | owner | Saves an enrollment and its slots in one transaction (`studentId`, `instrumentId`, `teacherId`, `planId`, `monthlyFee`, `startDate`, `dueDay`, `status` active/ended, `slotIds`); answers `id`. 422 when the slots don't match the plan, are another teacher's, inactive or full, or the student has an overlapping class. |
| `GET /enrollments/fee-differences`, `POST /enrollments/fee-readjustment/preview`, `POST /enrollments/fee-readjustment` | owner | The differences list is the active enrollments whose fee is not today's plan price. The two POSTs take `{"fromMonth": "2027-01", "enrollmentIds": [...]}` (the current or the next month) and answer `{enrollments, openInvoices, paidInvoicesKept, monthlyBefore, monthlyAfter}`; `preview` changes nothing, the other sets the plan's price on the enrollments and on their open invoices from that month on. Paid invoices and earlier months never change. 422 when an id is no longer in the list, 400 for another month or no ids. ADR 0073. |
| `POST /lessons/generate?date=2027-03-01` | any role | Opens a day: creates the lessons of the caller's school for slots with students that day and brings their attendance up to date; answers `created`. Repeatable. |
| `GET /lessons?from=2027-03-01&to=2027-03-07` | any role | Opens each day of the period (up to 31 days) and lists its lessons with room, teacher, students, attendance, the make-up of each missed student and the holidays; a moved lesson carries `movedFromDate`, and the day it left `movedToDate`. A teacher gets only their own lessons, or all of the school's with `agenda_view_others` (ADR 0064), without the report and notes of other teachers' lessons; other teachers' names come from `teacher_name_of`, and students the teacher can't see show as "Aluno". |
| `PUT /lessons/{id}/record` | owner, lesson's teacher (403 for another teacher's lesson) | Saves the report and the attendance (`present`, `absent`, `absent_makeup`, or null to unmark); the database rules apply (no marks before the day, on a cancelled lesson or on a holiday) and answer 422. 404 for a lesson the caller can't see. |
| `PUT /lessons/{id}/status` | owner, lesson's teacher with `lessons_cancel` (403 for another teacher's lesson) | `{"cancelled": true}` cancels the lesson, `false` brings it back (`held` if every student was marked, else `scheduled`). |
| `POST /lessons/{id}/makeup`, `DELETE /lessons/{id}/makeup/{studentId}` | owner, lesson's teacher (403 for another teacher's lesson) | Schedules (or moves) and removes the make-up of a student who missed with `absent_makeup`; 201 with the new lesson `id`, 204 on delete. Clashes and past dates are 422. |
| `POST /lessons/{id}/move`, `DELETE /lessons/{id}/move` | owner, lesson's teacher with `lessons_move_own`, another teacher's lesson with `lessons_move_others` (and `agenda_view_others` to see it) | Moves one lesson to another date, time or room (`date`, `startTime`, `roomId`; 200 with the `id` of the lesson on the new day, the same `id` when a moved lesson is moved again) and undoes it (204; `id` of either of the two lessons). The old day stays cancelled until the undo. 422 for a cancelled, make-up, recorded or already ended lesson, a past time, a holiday, more than a year ahead, or a busy teacher, student or room; 404 for a lesson the caller can't see or a room of another school. |
| `PUT /holidays/{date}`, `DELETE /holidays/{date}` | owner | Marks a holiday (optional `name`) and unmarks it; 204. |
| `GET /home` | any role | Home screen summary for today: for the owner `money` (overdue, due today, payouts to pay: count and total) and `attention` (open invoices up to today and pending payouts per teacher); for everyone `lessons` of the day (not cancelled, with number of students) and `trials` (scheduled trial classes of the day). A teacher gets no money and sees only their own lessons and leads. Like `GET /lessons`, it first generates the day's missing lessons. |
| `GET /leads` | owner, teacher with `trial_result` or `leads_manage` | Lists the school's leads (people with a trial class) with instrument, teacher, `trialClassAt` (UTC instant), `status` and `studentId`. A teacher gets only their own. |
| `POST /leads`, `PUT /leads/{id}` | owner, teacher with `leads_manage` | Saves a lead (`name`, `phone`, `instrumentId`, `teacherId`, `trialClassAt` with offset, `status` scheduled/attended/dropped); 201 or 200 with `id`. A lead already enrolled keeps that status. Unknown instrument or teacher is 400. For a teacher, `teacherId` is always their own id, a new lead starts scheduled, the status changes only with `trial_result`, and an enrolled lead is 422. |
| `PUT /leads/{id}/status` | owner, lead's teacher | `{"status": "attended"}`: records how the trial class went. An enrolled lead is 422. |
| `PUT /leads/{id}/student` | owner, lead's teacher with `leads_manage` | `{"studentId": 7}`: marks the lead as enrolled with that student. |
| `DELETE /leads/{id}` | owner | Deletes a lead (204). 404 for another school's lead; a teacher gets 403. |
| `GET /students`, `GET /students/{id}` | any role | The school's students (a teacher gets only the students RLS shows them) with `name`, `birthDate`, `phone`, `instagram`, `specialNeeds`, `active` and `guardian` (`name`, `phone`; `cpf` only for the administrator). 404 for another school's student. |
| `GET /students/{id}/lessons` | any role | The student's past lessons (up to 400, newest first) that have an attendance row: `date`, `startTime`, `lessonStatus`, `report`, `teacherName`, `attendance`, `note` and `makeup` (true for a lesson that replaces a missed one). A teacher sees only their own lessons of the student (the `teachers` join keeps it so, even with `agenda_view_others`); 404 when the student isn't visible. |
| `POST /students`, `PUT /students/{id}`, `DELETE /students/{id}` | owner | Saves a student with its optional `guardian` in one transaction (without `guardian` an edit keeps the current one; with it, the current one is edited or created); 201 or 200 with `id`, 204 on delete. A delete the database refuses (paid invoice, marked attendance, student from a lead) answers 422 with its message. |

Every other path needs a token. A missing, expired, badly signed or foreign token gets **401**.

**Active role** ([ADR 0042](../../docs/adr/0042-active-role-and-school-isolation.md)): the app sends `X-Role: owner` or
`X-Role: teacher`. An unknown value gets **400**. Endpoints that check the caller (`sql.caller`) answer **403** when the
login has no active role or no school, or doesn't hold the role sent (or it ended), and **400** when there is no header
and the login has more than one role. The school always comes from the login, never from the request.

A teacher also needs the switch the administrator can turn off for the action (`students_view_own`, `enrollments_view_own`, `trial_result`, `attendance_record`, `makeup_schedule`, `lessons_move_own`, `own_payouts`, ADR 0060; and, off by default, `students_view_others`, `students_manage`, `guardian_cpf_view`, `students_delete`, ADR 0061; `enrollments_manage`, `enrollments_end_delete`, `enrollment_fee_view`, ADR 0062; `leads_manage`, ADR 0063; `lessons_cancel`, `lessons_move_others`, `agenda_view_others`, ADR 0064; `slots_manage`, ADR 0065; `invoices_view`, `payouts_view_others`, ADR 0066; `school_edit`, ADR 0067; `teachers_manage`, ADR 0068): student and enrollment lists, leads and their result, attendance records, make-ups, moving a lesson, cancelling a lesson, viewing the agenda of other teachers, creating, editing and deleting own slots, `GET /payouts/mine`, the invoices of own students and the payouts of the other teachers. Without it the API answers **403** "O administrador não liberou isso para o seu perfil." `UserSql.permissions` is the one place outside a repository that reads the overrides, like `caller`.

## Code

How the code is organized: one package per business area with controller, service and repository and plain SQL
([ADR 0034](../../docs/adr/0034-api-organized-by-business-area.md)), on a shared foundation for tokens, the user
transaction, errors and DTOs ([ADR 0040](../../docs/adr/0040-api-shared-foundation.md)).

| Path | What it is |
|------|------------|
| `shared/security/SecurityConfig.kt` | Health is open, everything else needs a Supabase token. The token is checked with the project's public keys (JWKS): signature (ES256 or RS256), `exp`, `iss`, `aud = authenticated` and a `sub` that is a UUID. |
| `shared/security/UserToken.kt` | The checked token's user id and claims, and the role asked for in `X-Role` (`requestedRole`). A controller declares a `UserToken` parameter (filled in by `UserTokenArgumentResolver`, which refuses an unknown role with 400) and passes it to the service. |
| `shared/security/Caller.kt`, `Role.kt` | Who is calling: id, active role (`OWNER` or `TEACHER`; `OWNER` is "administrador" in the app, ADR 0041) and school. `Caller.resolve` applies the header rules above; `requireOwner()` refuses a teacher with 403. |
| `shared/database/UserDatabase.kt` | `asUser(token) { sql -> ... }` runs the work in a transaction as the `authenticated` role, with the token's claims set like Supabase does (`request.jwt.claims`) and the requested role in `request.headers` (`x-role`), so `auth.uid()`, `active_role()` and RLS work, with the 8-second statement timeout Supabase gives that role. Every query made for a user goes through it; don't call it inside another transaction (it refuses). |
| `shared/database/UserSql.kt` | What `asUser` hands the work: `sql.sql(query)` for repositories, and `sql.caller`, read from `user_roles` (active roles) and `current_school_id()` the first time it is asked for, with the header rules above. Repository methods take a `UserSql`, never a `JdbcClient`; it refuses to query once its transaction has ended. |
| `shared/web/ApiException.kt` | What services throw to refuse a request: `BadRequestException` (400), `NotFoundException` (404), `ForbiddenException` (403), `ConflictException` (409), `BusinessRuleException` (422), each with a Portuguese message. |
| `shared/web/ErrorHandler.kt` | Turns every error raised by a controller or service into `{"message": "..."}` (below). 401s from the token check never reach it. |
| `shared/security/SupabaseProperties.kt` | `supabase.url`, from which the issuer and the JWKS address are derived. |
| `students/` | Students and their guardians: the administrator reads the guardian's CPF, a teacher reads the guardian through `teacher_guardians` (no CPF). Rules are in the service; the delete rules stay in the database (migration 0021). |
| `home/` | Read-only summary for the home screen; composes `LessonService` and `LeadService`, so the role rules stay in them. |
| `leads/` | Trial-class leads and their result, registered and converted by the owner or by a teacher with `leads_manage`; converting one into a student is the site creating the student, then calling `PUT /leads/{id}/student`. |
| `slots/`, `enrollments/`, `lessons/` | Weekly slots, enrollments and opening a day ([ADR 0050](../../docs/adr/0050-enrollments-slots-and-lessons-in-the-api.md)). Their write rules are in the services; the room and teacher conflict constraints stay in the database. |
| `permissions/` | What teachers may do, set by the administrator ([ADR 0060](../../docs/adr/0060-teacher-permissions.md)). `shared/security/Permission.kt` lists the actions and their defaults, `UserSql.permissions` holds the caller's, and services call `sql.permissions.require(Permission.X)` after the role check. |
| `invoices/`, `payouts/` | Monthly fees and teacher payouts ([ADR 0044](../../docs/adr/0044-billing-in-the-api.md)). Teachers get 403 on all of it except `GET /payouts/mine`, their own payouts (ADR 0060), and the reads of `invoices_view` and `payouts_view_others` (ADR 0066); paying, undoing and generating stay with the administrator. The payout itself is created by the `trg_create_payout` trigger when an invoice becomes paid. |
| `recovery/` | Password links and the person's own phone and e-mail (ADR 0072): `RecoveryService`, `LoginChangeService`, tokens stored only as SHA-256 (`password_reset_tokens`) and the contact e-mails in `profile_emails`. `shared/email/` sends through Brevo's HTTP API and `shared/ratelimit/` limits requests per IP. |
| `teachers/`, `notifications/` | Teacher invites and Web Push (subscriptions, VAPID keys, the daily summary, `webpush/` with the RFC 8291 encryption). `shared/supabase/AuthAdmin.kt` talks to Supabase's admin API with `SUPABASE_SECRET_KEY`; `shared/jobs/JobGuard.kt` checks `X-Job-Token` against `JOBS_TOKEN`. |
| `profiles/` | `GET /profile`, the smallest example of an area: `ProfileController` (HTTP only), `ProfileService` (opens the `asUser` transaction, refuses with 404), `ProfileRepository` (the query, mapped to `Profile`) and `dto/ProfileResponse.kt` (the JSON). |

A new area, step by step:

1. `dto/`: request classes with Bean Validation, each constraint with a Portuguese `message` and the `@field:` target (`@field:NotBlank(message = "Informe o nome.")`; a plain `@NotBlank` on a Kotlin constructor parameter is ignored); response classes with a `toResponse()` from the domain class.
2. Controller: `@Valid @RequestBody` for the input, a `UserToken` parameter, one call to the service, the response DTO back. No rules, no SQL.
3. Service: one `db.asUser(token) { sql -> ... }` per use case; checks the caller (`sql.caller`), applies the rules, throws `ApiException`s, calls repositories (its own area's only; another area through its service). Every query filters by `sql.caller.schoolId` as well as through RLS, so an id of another school answers 404.
4. Repository: one method per query, `UserSql` as the first parameter, explicit row mapping to domain classes. No rules.
5. Tests: HTTP tests for each endpoint with owner, teacher and another teacher plus the role cases in ADR 0041 (Consequences) and the two-school cases in ADR 0042 (`OWNER_B` reads, creates, changes and deletes nothing of school A), and each refusal's `message`; unit tests for rules that need no database.

## Why the code is the way it is

The code has no comments (see `CLAUDE.md`); the reasons behind its less obvious choices are here.

**Tokens (`shared/security/`)**
- Supabase signs access tokens with ES256 by default; RS256 is the other asymmetric choice in its dashboard. No other algorithm is accepted, so an HS256 or unsigned token gets 401.
- CSRF protection is off because the API takes bearer tokens only, never cookies, so there is no session for a forged request to ride on.
- The `sub` has to be a UUID because it is the user's id in `profiles` and `auth.users`; anything else gets 401 instead of a 500 later.
- Controllers get a `UserToken`, not Spring's `Jwt`, so services and repositories don't depend on Spring Security.
- CORS lets the web app, which is on another site (Cloudflare Pages), call the API from the browser. Only the listed sites are allowed, with the `Authorization`, `Content-Type` and `X-Role` headers. The Android app isn't a browser and isn't affected.

**Errors shown in the app**
- The app shows the `message` field of a 4xx answer's JSON as is, like the Portuguese messages raised by our SQL (ADR 0018), except on 401 and 403, which get the app's own session and permission texts ([ADR 0037](../../docs/adr/0037-api-error-messages-shown-to-users.md)). New endpoints that refuse a request for a business reason answer with a `message` in Portuguese.
- Inside controllers, `ErrorHandler` writes every `message` itself. Errors outside them (Spring's `/error` page) leave `message` empty because `server.error.include-message` isn't set, so the app shows its own text for those. Don't set it: Spring's English messages would reach users.

**Paths (`profiles/ProfileController.kt`)**
- `GET /me` was renamed `GET /profile`. The old path still answers because an installed APK keeps calling it until it is updated, and because the web app and the API are deployed by separate workflows, so for a few minutes either can be newer than the other. Remove `/me` once every phone has an APK that calls `/profile`.

**Errors (`shared/web/ErrorHandler.kt`)**
- Database errors are translated with the same texts as the app's `friendlyError`: `raise exception` (P0001) passes through as 422, since our SQL's messages are already in Portuguese (ADR 0018); unique (23505), foreign key (23503) and exclusion (23P01) violations answer 409; not null (23502) and check (23514) 422; RLS (42501) 403. Any other SQLSTATE is a bug and answers 500.
- Spring's own errors (`ErrorResponse`: unknown path, wrong method, bad parameter type) keep their status, with an empty `message` so the app shows its own text; their English text never reaches users.
- A 500's `message` is always empty, and the exception is logged.
- A 403's `message` isn't shown: the app uses its own permission text (ADR 0037). Write one anyway, for logs and tests.
- Validation errors (`@Valid` body or constraints on parameters) answer 400 with the first constraint's message; an unreadable body or a path or query value of the wrong type answers 400 with a fixed text.
- Bean Validation's default messages are in English, so every constraint sets its own `message`.

**Database as the user (`shared/database/`)**
- It works the way Supabase's REST API does, so RLS and the SQL functions apply exactly as they do for the app (step 1 of the migration in ADR 0033).
- `set_config(..., true)` (the `is_local` flag) ends with the transaction, so nothing is left on the connection for the next request.
- `asUser` refuses to run inside an outer transaction because the role and claims would then last until that outer transaction ends.
- `set_config('role', ...)`, like `SET ROLE`, doesn't apply the role's own settings, so the 8-second `statement_timeout` Supabase gives `authenticated` is set by hand.
- The role, the timeout and the claims go in one `select set_config(...)` statement: the database is far from the API, so every statement is a round trip (ADR 0056).
- Both `request.jwt.claims` and `request.jwt.claim.sub` are set: Supabase's `auth.uid()` reads the first, the local test stub (`supabase/tests/auth_stub.sql`) the second.
- `UserSql` has an `internal` constructor and is created only by `asUser`, so a repository, which asks for one, can't run with the injected `JdbcClient`, which is `postgres` and skips RLS.
- `sql.caller` is read lazily inside the transaction: endpoints that don't check the role pay nothing, and those that do pay one small query in the transaction they already have.
- `request.headers` gets `{"x-role": ...}` like Supabase's REST API sets it from the request, so `active_role()` gives the same answer to the API and to the app's direct calls (ADR 0042). The role is one of the enum's values or null (the resolver refuses anything else), so it never carries arbitrary text into SQL.
- The `@Suppress("UNCHECKED_CAST")` is there because `TransactionTemplate.execute` is typed as nullable for Java callers; it returns whatever the work returns.

**Configuration (`application.yml`, `build.gradle.kts`)**
- The database health check is off: health says whether the API is up, and a paused Supabase project shouldn't make the host restart the API.
- `postgresql` is a compile dependency, not runtime only, because the error handler reads `PSQLException`'s SQLSTATE and server message.
- Spring Boot 3.5 manages Kotlin 1.9, so `kotlin.version` is set to keep Kotlin's libraries on the plugin's version.
- The tests read `supabase/` (the `supabaseDir` property) so they build the database from the same files as production.

**Tests (`ApiTestBase.kt`)**
- The database and the stand-in JWKS start once for all tests.
- The pool has one connection, so a test can see whether a request left a role or claims behind on it.
- The test users are inserted into `auth.users`, and the trigger there creates their profiles: the first login becomes the owner, the next a teacher, and each joins the school created by migration 0022 (Educação Musical). `OWNER_WHO_TEACHES` gets the administrator role on top (its `profiles.role` stays `teacher`, which shows it no longer decides access), `ENDED` has its role ended, then a second school (Escola B) is created with its administrator `OWNER_B` and a room; `NO_SCHOOL`, created after it, joins no school.
- `ActiveRoleTest` uses a controller that exists only in the tests, like `ErrorHandlerTest`, because no business endpoint checks the caller yet.

**Checks (`.github/workflows/api.yml`)**
- They run on pull requests only, and only when the API or the schema it is tested against changes (ADRs 0025, 0033). Testcontainers uses the runner's Docker for PostgreSQL.
- The `native-image` job builds the Docker image and starts it with placeholder settings: the JVM tests can't show that the native image starts, and health doesn't touch the database, so no database is needed. It checks health answers `UP` and `/profile` without a token answers 401.

**Native image (`Dockerfile`, `build.gradle.kts`)**
- The build stage installs `findutils` because `gradlew` needs `xargs`, which the slim GraalVM image may not have.
- It resolves the dependencies before copying the source, so a local rebuild after a code change reuses that layer. In CI every run starts fresh.
- `-H:+StaticExecutableWithDynamicLibC` (GraalVM for JDK 21 names it this way, behind `-H:+UnlockExperimentalVMOptions`) links everything except glibc into the binary, so the small distroless base image, which has glibc and little else, is enough. The `nonroot` variant runs it without root.
- `--enable-https` is needed for the API to fetch Supabase's public keys (JWKS) over HTTPS; a native image leaves it off by default.
- `-march=compatibility` builds for any x86-64 machine, so the same image runs on Fly.io (plan B in ADR 0036) or older hardware.
- `processTestAot` is off: the tests run on the JVM, and preparing them for a native build would start their PostgreSQL during the build.
- The native image is only started, never sent a real token, in the checks: a problem on the token path shows on the first request with one.
- `server.port` reads `PORT` because Cloud Run says which port to listen on through it.

**Deploy (the `api` job of `.github/workflows/deploy.yml`)**
- It waits for the migrations of the same merge, and doesn't run if they fail (ADR 0048).
- Deploys don't cancel each other (`cancel-in-progress: false`), so a deploy is never stopped halfway.
- The new revision gets no traffic until its checks pass at its `candidate` tag address; `--to-latest` then also undoes an earlier rollback. The first deploy creates the service, where `--no-traffic` isn't allowed.
- A change only to `apps/api/README.md` or `apps/api/docs/` doesn't deploy.
- The Supabase URL is written in the workflow like in the web app's job and in `android-apk.yml`; it isn't a secret. The database settings are, and Cloud Run reads them from Secret Manager.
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
| `SUPABASE_SECRET_KEY` | Optional. The Supabase secret key (`sb_secret_...`); without it `POST /teachers/{id}/invite` answers 503. |
| `BREVO_API_KEY` | Optional. Brevo's API key; with `BREVO_SENDER_EMAIL` it lets the API send the password link and the e-mail confirmations (ADR 0072). Without them reset requests send nothing and an e-mail change answers 503. |
| `BREVO_SENDER_EMAIL` | Optional. The sender address verified in Brevo. `BREVO_SENDER_NAME` (default "Educação Musical") is the name shown. |
| `SITE_URL` | Optional. The site the e-mailed links open; default `https://educacao-musical.pages.dev`. |
| `JOBS_TOKEN` | Optional. What `POST /jobs/daily-summary` expects in `X-Job-Token`; without it the endpoint answers 503. |
| `PUSH_CONTACT` | Optional. The contact address in the Web Push signature; default the web app's address. |
| `CORS_ALLOWED_ORIGINS` | Optional. Sites whose pages may call the API from the browser, separated by commas; `*` matches any part. Default: the web app (`https://educacao-musical.pages.dev`), the address of each Cloudflare Pages deploy (`https://<hash>.educacao-musical.pages.dev`, what opens when a deploy link is followed) and `http://localhost:[*]` (any local port, for `flutter run -d chrome`). |

`prepareThreshold=0` is needed because the transaction-mode pooler can hand each transaction a different server
connection, so prepared statements can't be kept.

Try it with a token from a signed-in session (e.g. the app's `Supabase.instance.client.auth.currentSession?.accessToken`):

```
curl http://localhost:8080/actuator/health
curl -H "Authorization: Bearer <access token>" http://localhost:8080/profile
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
