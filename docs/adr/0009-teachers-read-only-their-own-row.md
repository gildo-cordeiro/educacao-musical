# 0009. Teachers read only their own teacher row

- Status: Accepted; login link amended by 0015
- Date: 2026-12-06

## Context

ADR 0004 let every teacher read the whole `teachers` table. That table holds each teacher's
Pix key and payout percentage, which only the owner should see.

## Decision

Migration `0002_teachers_see_only_themselves.sql` replaces the policy `teacher_read_teachers`
(all rows) with `teacher_read_self` (`id = my_teacher_id()`). Teachers still read all
`instruments`, `rooms`, `plans` and `teacher_instruments`. The rest of ADR 0004 stays.

The same migration adds `save_teacher`, which saves a teacher, their instruments and their login
link in one transaction, so a failed step never leaves half-saved data.

## Consequences

- Screens shown to teachers can't list or join other teachers.
- The owner's access doesn't change.
