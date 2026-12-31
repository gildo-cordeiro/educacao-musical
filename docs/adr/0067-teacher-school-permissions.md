# 0067. Teachers editing the catalog and the school data

- Status: Accepted
- Date: 2026-12-31

## Context

*Instrumentos, salas e planos* and *Dados da escola* are the administrator's. Two of the three switches of the school group stayed "em breve" after [ADR 0066](0066-teacher-finance-permissions.md): `catalog_manage` and `school_edit`. The third, `teachers_manage`, opens teachers' pay and logins and has its own decision.

## Decision

- With `catalog_manage` (off by default) a teacher creates, edits and deletes instruments, rooms and plans. Migration 0040 adds the three policies per table (insert, update, delete) for a teacher with the switch, always inside their own school, so a row cannot be moved to another school. Deleting something in use still fails on the foreign keys, which run regardless of RLS, and the API answers as it does for the administrator. The switch includes the prices of the plans: a teacher with it reads and changes them, and the hint on the permissions screen says so.
- The catalog screen shows a teacher only the three lists. The students-per-instrument, seats-per-room and enrollments-per-plan figures come from the enrollments, slots and teachers lists, which a teacher does not read, so they are not loaded.
- With `school_edit` (off by default) a teacher reads and saves the school's name, city, phone and accent color, and sends or removes the logo. The school is written through `ServiceDatabase.run` ([ADR 0045](0045-creating-a-school.md)), so the rule lives only in `SchoolService`: for a teacher the service keeps the CNPJ, the Pix key and the default payout percentage as they are, ignores what the request carries for them and answers with the Pix key empty and the percentage 0. The site hides those three fields for a teacher.
- `catalog_manage` and `school_edit` become `available` in `Permission`.

## Consequences

- Without a database policy for `schools`, the direct Supabase path stays closed for a teacher; only the API changes the school, as before.
- A teacher with `catalog_manage` can raise or lower the price of new enrollments, because the plan price is copied to a new enrollment ([ADR 0062](0062-teacher-enrollment-permissions.md)); the administrator decides to hand that over by turning the switch on.
- `teachers_manage` stays "em breve".
