# 0063. Teachers registering and converting their own leads

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0011](0011-teachers-record-only-the-trial-result.md) let a teacher only record the result of their own trial classes, and the `guard_teacher_lead_update` trigger enforced it. [ADR 0060](0060-teacher-permissions.md) made the result a switch (`trial_result`, on by default) and added `leads_manage`, off by default, for registering leads and converting them into students.

## Decision

- `leads_manage` becomes available on the permissions screen and stays off by default.
- With `leads_manage` a teacher registers a lead, edits its details and converts it into a student, always on their own leads: the API forces `teacher_id` to the teacher's own id, whatever the request says, and the policies check `teacher_id = my_teacher_id()`. Deleting a lead stays with the administrator, since no switch covers it.
- `trial_result` keeps being the only way to change a lead's result. A teacher with `leads_manage` and without `trial_result` edits the details, and the status stays as it was.
- Converting needs `leads_manage`; the site shows the button only when the teacher also has `students_manage`, because the first step of the conversion creates the student. After it, the enrollment form opens only with `enrollments_manage`.
- Migration 0036 replaces the old trigger with `protect_lead_for_teachers`, a `before insert or update` trigger that enforces the same rules for any caller, not only the API: a new lead starts `scheduled` and without a student, a status change needs `trial_result` (or `leads_manage` to `enrolled`), any other column change (compared as a whole row, so a column added later is covered too) needs `leads_manage`, and a converted lead is locked, as before.
- The leads screen needs either switch, so the navigation entry accepts a list of permissions (any of them opens the screen).
- The teacher's lead form has no teacher field, because a teacher cannot list teachers and the lead is always theirs.

## Consequences

- As in ADR 0060, the switches bind through the API; a teacher who calls Supabase directly can still read their own leads with both switches off, which the policy `teacher_read_leads` has always allowed.
- The messages of the old trigger ("O professor só pode registrar o resultado…", "Só o dono pode matricular…") became the standard "O administrador não liberou isso para o seu perfil."
- A lead cannot be handed to another teacher by a teacher; that stays an administrator task.
