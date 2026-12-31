# 0060. Teacher permissions set by the administrator

- Status: Accepted
- Date: 2026-12-31

## Context

What a teacher can do was fixed in code: the API refuses some actions with `requireOwner`, RLS hides some rows, and the site shows or hides buttons by role.
The administrator asked for the opposite: every action a teacher might take is a switch in the administrator's settings, one flat list with no split between "can" and "cannot", and the site shows a teacher only what was released.
A teacher also needs to see their own payouts. A payout amount divided by the teacher's percentage reveals the student's monthly fee, which the administrator decided on 2026-12-07 that teachers never see (ADR 0024).

Related: ADR 0009, 0011, 0024, 0035.

## Decision

- One list of 26 actions, defined once in the API (`Permission`, with its group, whether it is on for teachers by default and whether it is available). The defaults reproduce today's behavior, so nothing changes until the administrator touches a switch: 7 are on, 19 are off.
- Overrides live in `teacher_permissions (school_id, permission, enabled)`, one row per school and action, with RLS (the administrator writes, teachers read their school's rows). A missing row means the default. The same value applies to every teacher of the school.
- The API enforces each switch in the service (`sql.permissions.require`), next to the role check; an administrator always passes. `GET /profile` returns the keys the active role holds, so the site hides menu entries and buttons. Changing the active profile loads the profile again, so the permissions of the previous profile are never kept.
- The administrator's screen is `GET /permissions/teachers` and `PUT /permissions/teachers/{key}`, owner only.
- Delivery in stages. Stage 1 (this change) makes the switches the API can enforce alone work: the 7 that are on by default (`own_payouts` among them, which can now be turned off) and the new `payouts_per_student`, off by default. The other 18 appear on the screen as disabled with "em breve", and the API refuses to change them, because turning them on needs new RLS policies and changes to the functions and triggers that call `is_owner()`. Stage 2 widens access through RLS, one group at a time.
- Teacher payouts: `my_payout_groups` and `my_payout_details` are SQL functions that run as the teacher and read only that teacher's rows. `GET /payouts/mine` returns totals per payment day by default; the per-student list needs the extra switch `payouts_per_student`, off by default, so a teacher cannot easily work out the monthly fee unless the administrator allows it. A day with a single payment still shows that student's amount, and the amount divided by the teacher's percentage is the fee; this limit is accepted.

## Consequences

- Stage 1 enforces a switch only in the API. RLS and the SQL functions still allow what is on by default, so a teacher who calls Supabase directly can bypass a switch that was turned off, as long as the mobile app and the site still read through Supabase. The guarantee is complete only after ADR 0033's last step.
- The switches gate the screens and endpoints they name: `students_view_own` and `enrollments_view_own` close the student and enrollment lists, but the agenda keeps showing the names of the students in the teacher's own lessons, which recording attendance needs. `trial_result` closes the leads list and the result of a trial class; the teacher's home then shows no trial classes instead of failing.
- The administrator controls the teacher's access without a release, and the API is the one place that enforces it; RLS keeps being the floor.
- Every new teacher-facing action must be added to `Permission` and checked in its service, and the site must hide its button with `can(...)`.
- Switches that are not available yet look finished on the screen but do nothing until stage 2; the "em breve" mark and the API refusal keep that honest.
- The per-school granularity is the same for all teachers; per-teacher overrides are not possible without a new table key.
