# 0041. School roles: administrator and teacher, one school per login, one active role at a time

- Status: Accepted; the active role (`X-Role`, `active_role()`) and the role picker done by [0042](0042-active-role-and-school-isolation.md)
- Date: 2026-12-13

## Context

The app had two roles, `owner` and `teacher` (`profiles.role`, migration 0001), built for one school. Before access
moves to the API module by module (ADR 0035, issues #99 to #103) and is isolated by school (#78), the roles a school
needs and what each may do had to be settled once, so the model and the access tests are written once (issue #110).

The questions were: which roles (owner, secretary, coordinator, teacher, student, guardian, platform support), fixed
roles or permissions per school, one person with more than one role, one login in several schools, and who invites and
removes people. Already decided: a teacher sees neither the monthly fee nor CPFs (ADR 0024) and cannot delete or cancel lessons (ADRs 0021, 0032);
students have no login yet (#25); records with history are never deleted (ADR 0032).

Gildo decided each point in the discussion of issue #110 on 2026-12-13.

## Decision

- **Two fixed staff roles.** *Administrador* runs the school and also does what a secretary would (sign-ups,
  enrollments, schedule, billing); there is no owner role and no secretary role apart from it. *Professor* keeps
  today's access. In the code the administrator stays `owner` (enum `user_role`, `Role.OWNER`): renaming the value would
  break every SQL function that compares with `'owner'`, and the term map of ADR 0007 covers the difference. Roles are
  fixed, not adjustable per school.
- **Later, not now.** A pedagogical coordinator, when a school needs one. Students and guardians (#25, #26) are not
  staff: their logins will link to `students` and `guardians`, not to `user_roles`. Platform support has no role in a
  school; whether and how it may see a school's data is issue #113. Until then Gildo stays an administrator of
  Educação Musical (ADR 0031).
- **One school per login.** A login belongs to one school, even after all its roles there have ended; someone who
  works in two schools has a login in each. The API finds the school from the login, not from the request.
- **Several roles per login, one active at a time.** A login may hold both roles in its school (an administrator who
  teaches). Permissions do not add up: on signing in, a login with more than one role picks the one it will use, and can
  switch from the menu; with one role it goes straight in. While using a role, the login sees and does only what that
  role allows. The API receives the active role with each request and checks that the login holds it.
- **`user_roles`** (renamed from `school_members`, migration 0023) has one row per role: key school + user + role,
  and `left_at` when the role ends. A role is ended, never deleted, so history (lessons, attendance, payouts) keeps the
  name (ADR 0032); giving it back clears `left_at`.
- **Only the administrator** invites, gives and removes roles, another administrator's included. A school always keeps
  at least one active administrator.

### Permissions

V see, C create, A change, X delete (only without history, ADR 0032), — nothing.

| Area | Administrator | Teacher |
| --- | --- | --- |
| Students and guardians (contact) | V C A X | V of their own students |
| CPF | V A | — |
| Enrollments and weekly slots | V C A X | V of their own, without the fee |
| Monthly fee amount | V A | — |
| Monthly fees and payments (open, mark paid, undo) | V C A X | — |
| Payouts | V C A X | — (not even their own: it would reveal the fee) |
| School totals and financial summary | V | — |
| Lessons (open a day, cancel, reschedule) | V C A, cancel | V of their own, no delete or cancel |
| Attendance and lesson report | V A | V A of their own lessons |
| Make-ups | V C A X | V C A of their own lessons |
| Leads and trial classes | V C A X | V of their own trial class, A of the result only |
| Catalog (instruments, rooms, plans and prices) | V C A X | V |
| Teachers | V C A X | V of their own row |
| School settings | V A | — |
| Invites, roles and removal | V C A X | — |
| Daily summary | receives it | — |

## Consequences

- Migration 0023 renames `school_members` to `user_roles`, keys it by role, adds `left_at`, refuses a second school for
  a login and refuses to leave a school without an active administrator. Administrators already linked to a teacher row
  get the teacher role too. Linking a login to a teacher now always gives it the teacher role.
- This supersedes ADR 0039 where it let one login join several schools, and adds the role cases below to the access
  tests of ADR 0035.
- Until #78, `profiles.role` still decides access in RLS and in the API's `Caller`, and changing it ends the old role in
  `user_roles` and starts the new one, except the teacher role of a login still linked to a teacher row. The active role and its header (`X-Role`) come with #78; the role picker and the
  team screen (invite, give and remove roles) with #79.
- Deleting a login in the Supabase dashboard still deletes its roles (cascade), and fails for the school's last
  administrator. The checks for one school and one administrator take no lock; two administrators removing each
  other at the same moment could pass both, so the team screen (#79) must lock the school while it changes roles.
- A teacher's login is their phone (ADR 0015), so the same phone cannot join a second school; that school needs another
  phone or an e-mail login.
- Every API module (#99 to #103) tests, besides administrator, teacher and another teacher (ADR 0035):
  - an administrator who also teaches, using the teacher role, gets 403 on payouts and sees neither fee nor CPF;
  - a teacher who sends the administrator role gets 403;
  - a role with `left_at` gets 403; a login whose roles all ended gets 403 on everything;
  - an administrator of school B can neither read nor change school A, even passing its ids (#78);
  - a login with more than one role and no active role gets 400; with one role the API uses it;
  - a login with no school gets 403.
- The app and the API say "administrador"; database error messages that still say "dono" change as each module moves
  to the API.
