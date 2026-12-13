# 0039. Every school in one database, separated by `school_id`

- Status: Proposed; one login in several schools and the roles in `school_members` superseded by [0041](0041-school-roles.md) (one school per login, `user_roles`, migration 0023); school isolation in RLS, the SQL functions and the daily summary done by [0042](0042-active-role-and-school-isolation.md), which also ends `profiles.role` deciding access
- Date: 2026-12-13

## Context

The app was built for one school, Educação Musical: the first login became the owner and the owner saw everything.
To offer it to other schools (issues #75–#90), each school's data has to be kept apart, and this has to be in place
before the business areas move to the API (ADR 0033, issues #99–#103), so each module is written once, already
filtered by school (issue #77). Issue #76 asked to compare two models:

- **One database, a `school_id` on every business table.** One deploy, one set of migrations for every school, one
  Supabase project to pay for. The separation is a filter that every query and policy must apply.
- **One Supabase project per school.** Total separation, but each new school is a project to create, migrate, back up
  and pay for, and every migration has to reach all of them.

## Decision

- **One database.** A `schools` table (name, CPF or CNPJ in `tax_id`, optional because a small school may not have a CNPJ yet, city, phone, logo, color, created at; with no check constraints, since ADR 0034 puts validations such as a valid CNPJ in the API service that will edit schools, #80) and a `school_id` on every business
  table: instruments, rooms, plans, teachers, teacher instruments, guardians, students, leads, enrollments, slots,
  enrollment slots, lessons, attendance, invoices, payouts and holidays. It is required and indexed. Per-login tables
  (`profiles`, `push_subscriptions`) and the app-wide push tables are not school data and have none.
- **A login is tied to schools by `school_members`** (school, login, role), instead of a single role on the profile, so a
  teacher who works at two schools keeps one login. The role uses today's `user_role` values (`owner`, `teacher`); the
  roles a school needs, and whether one person can hold two roles in a school, are decided in issue #110. Adding a
  value later is an `alter type`, and two roles per person only changes the table's key.
- **The app never chooses the school.** `current_school_id()` is the caller's school: the only school their login
  belongs to. While the app still writes tables directly, a trigger (`set_school_id`) fills `school_id` from it and
  ignores any value sent. Rows that belong to another row (an invoice to its enrollment, a payout to its invoice,
  a lesson to its teacher, attendance to its lesson, the link tables to their teacher or enrollment) take that row's
  school, so a function that writes them without a login (the daily summary) still gets it right. Without a login and
  without a value, as in the SQL Editor, it falls back to the only school, if there is just one. A row never changes
  school. Once the API writes the tables (ADR 0035), it passes the caller's school itself.
- **A login in more than one school has no current school yet**, and can't save until it has one. Choosing the active
  school (a selector in the app, or the API picking it from the request) comes with the sign-up and settings work
  (#79, #80) and the isolation in the API (#78).
- **Names that were unique overall are unique per school**: instruments, rooms and plans (case and spaces ignored), and a
  holiday is one per school and date.
- **The current school is migrated in place** (migration 0022): it becomes "Educação Musical", every existing row gets its
  id, and every login gets a membership with its current role. The migration adds the column with that school as the
  default and then drops the default, so no existing row is rewritten by an `update` and no trigger runs on old data.
- **One step at a time.** `is_owner()`, `my_teacher_id()` and the RLS policies stay as they are in this step:
  `profiles.role` still decides the role, and the trigger `sync_member_role` copies a change to the memberships.
  Issue #78 makes the API, and RLS while the app still reaches the tables, filter by school and check the role per
  school; then `profiles.role` goes away.

## Consequences

- A new school is a row, not a project. Migrations, backups and costs stay the same as for one school.
- One forgotten filter could show one school's data to another. Until #78, RLS doesn't filter by school, so a second
  school must not be created before #78 is done; with only Educação Musical nothing changes for its users.
- Every new business table needs a `school_id`, its index and the `set_school_id` trigger, and its unique rules must
  include `school_id`.
- Functions that work across all rows (opening a month's invoices or a day's lessons, the daily summary, the teacher
  invite) still act on every school; #78 limits them to the caller's school.
