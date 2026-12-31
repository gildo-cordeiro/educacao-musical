# 0069. The catalog is only the administrator's

- Status: Accepted
- Date: 2026-12-31

## Context

[ADR 0067](0067-teacher-school-permissions.md) let the administrator hand *Instrumentos, salas e planos* to teachers with the switch `catalog_manage`. The administrator, asked whether only they manage the catalog, decided that it stays only theirs: prices and the offer of the school are not something a teacher changes.

## Decision

- The switch `catalog_manage` leaves the list. `Permission` has 25 entries, and the permissions screen no longer shows it. A request that names it answers 400 "Permissão desconhecida.", like any key the API does not know.
- Migration 0042 drops the nine teacher policies of ADR 0067 (insert, update and delete on `instruments`, `rooms` and `plans`) and deletes the `catalog_manage` rows of `teacher_permissions`, so the direct Supabase path closes for a teacher too. A teacher keeps reading the three lists, which the enrollment and agenda forms need.
- `CatalogService` goes back to `caller.requireOwner()` on every write, and the rule that refused a teacher to delete an instrument taught by teachers, with its repository query, goes away with the switch. The site gives *Instrumentos, salas e planos* to the administrator only, and the catalog screen shows the figures again without the teacher mode.
- The rest of ADR 0067 stands: `school_edit` and `PUT /school/profile`.

## Consequences

- A teacher can no longer change plan prices, so the cost described in the consequences of ADR 0067 (a teacher changing the price of new enrollments, which [ADR 0062](0062-teacher-enrollment-permissions.md) copies from the plan) is gone.
- [ADR 0060](0060-teacher-permissions.md) counts 26 actions; the list now has 25 (7 on by default, 18 off), and `lessons_delete` is still the only one "em breve".
