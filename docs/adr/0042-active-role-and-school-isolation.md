# 0042. Active role in a header, and each school sees only itself

- Status: Accepted
- Date: 2026-12-13

## Context

ADR 0041 decided that a login may hold more than one role in its school and uses one at a time, picked after signing
in, and that the API receives the active role with each request (`X-Role`). Until now `profiles.role` decided access
in RLS and in the API, and RLS, the SQL functions, the daily summary and the teacher invite did not look at the school
(ADR 0039), so a second school could not be created (issue #78).

The app still reads and writes most tables directly through Supabase (ADR 0033) until each module moves to the API
(#99 to #104). So the active role has to reach the database too, not only the API, or an administrator who picked the
teacher role would still read the fees through RLS.

## Decision

- **The active role travels in the `X-Role` header** (`owner` or `teacher`), to the API and to Supabase. Supabase's
  REST API (PostgREST) hands the request headers to SQL in `request.headers`, and the API's `asUser` sets the same
  setting, so one SQL function, `active_role()`, decides the role in both paths: the header's role if the login holds
  it with no `left_at`; with no header, the login's only active role; otherwise none. `is_owner()` and `my_teacher_id()`
  use it, so permissions never add up. The header can only narrow what the login already holds; it never grants a role.
- **The API checks it before any rule** (`sql.caller`): no active role or no school, 403; a role the login doesn't
  hold or that ended, 403; no header with more than one role, 400; an unknown value, 400. `GET /profile` is the
  exception: it lists the login's active roles (`roles`) and says which one is active (`role`, null when the app must
  ask), so the app can show the role picker.
- **The school always comes from the login** (`current_school_id()`, from `user_roles`), never from the request.
  Every RLS policy also filters by `school_id = current_school_id()`, and the `security definer` functions that act on
  many rows or on an id (opening invoices and lessons, payouts, the teacher invite and form, make-ups) filter or check
  the school the same way. An id of another school answers as not found.
- **A row cannot point to another school's row.** A trigger, `verify_same_school`, checks every foreign key between
  two school tables (an enrollment's student, teacher, plan; a slot's room; and so on) and refuses with
  "Cadastro não encontrado." Foreign keys skip RLS, so without it an administrator of B could link a student of A.
- **The daily summary is per school**: each school's active administrators get that school's totals, and
  `daily_summary_runs` records the run per school and day.
- **`profiles.role` no longer decides access.** It is still written (new logins, `sync_member_role`) and still
  keeps `user_roles` in step when it changes, until the team screen (#79) gives and ends roles directly.
- **The app** asks `GET /profile` after login. With one role it goes in; with more, it shows the role picker, then
  remembers the choice on the device (per login, `shared_preferences`) and offers **Trocar perfil** on the home screen, without signing out.

## Consequences

- An app version that doesn't send the header still works for a login with one role. A login with two roles (an
  administrator who also teaches) sees nothing through RLS, and gets 400 from the API, until the app is updated. The web
  app updates on the deploy that follows the merge; the APK has to be installed again.
- `invite-teacher` forwards `X-Role` to the database with the caller's token; both Edge Functions allow it in CORS,
  because the app sends it to every Supabase database and functions call. The app doesn't send it to login calls.
- `active_role()` reads one table per call; the policies wrap `is_owner()`, `my_teacher_id()` and `current_school_id()`
  in `select`, so PostgreSQL runs them once per query, not once per row. `is_my_student()` and `is_my_slot()` still run
  per row, as before.
- Migration 0024 adds `verify_same_school` to the foreign keys that exist today. A new table or foreign key between two
  school tables adds its own trigger, and its policies filter by school ([architecture.md](../architecture.md)).
- Each API module (#99 onward) keeps the access cases of ADR 0041 and adds the two-school cases: an administrator and
  a teacher of A neither read, create, change nor delete anything of B. `supabase/tests/school_isolation_test.sql`
  has the same cases for RLS and the SQL functions while the app still reads tables directly.
- Platform support (seeing a school to help it) is still issue #113.
