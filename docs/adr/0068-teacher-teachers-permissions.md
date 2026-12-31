# 0068. Teachers managing teacher records

- Status: Accepted
- Date: 2026-12-31

## Context

`teachers_manage` was the last teacher switch still "em breve" ([ADR 0067](0067-teacher-school-permissions.md)). A teacher row holds the payout percentage and the Pix key, and `GET /teachers` is the administrator's. Giving a teacher the table would hand over the pay of every colleague, and `UPDATE`/`DELETE` through RLS needs `SELECT` on the same rows, so policies on `teachers` would open it.

## Decision

- With `teachers_manage` (off by default) a teacher lists, creates, edits and deletes teachers (name, phone, active, instruments) on *Professores*. It never reaches the table: migration 0041 adds four `security definer` functions that check the switch and the school, `teacher_directory`, `teacher_directory_instruments`, `teacher_save` and `teacher_remove`, listed in `access_rules_test.sql`.
- The pay stays with the administrator: the functions never return the payout percentage or the Pix key, a new teacher gets the school's default payout, and an edit never touches either, whatever the request carries. The form hides both fields.
- Access to the app stays with the administrator: the invite endpoint and the login code are unchanged (administrator only), a teacher with a login still cannot be deleted ([ADR 0032](0032-delete-only-without-history.md)), and nobody deletes their own record.
- The API answers a teacher with `pixKey` null, `payoutPercentage` 0 and no login email. `teachers_manage` becomes `available`.

## Consequences

- A teacher with the switch can change the phone of a colleague who already has a login; the login keeps working until the administrator invites the new phone, as when the administrator edits it.
- A teacher with the switch can also put their own number on a colleague who has no login yet; the administrator builds the invite from the phone shown on the form, so they should check the number before inviting. The site hides the "já entra no app" hint from the teacher.
- Every switch is now available except `lessons_delete`, which has no feature in the app ([ADR 0069](0069-catalog-owner-only.md) later removed `catalog_manage`, leaving 25).
