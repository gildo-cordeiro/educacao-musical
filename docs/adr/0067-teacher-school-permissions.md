# 0067. Teachers editing the catalog and the school data

- Status: Accepted, in part superseded by [ADR 0069](0069-catalog-owner-only.md) (the catalog goes back to the administrator)
- Date: 2026-12-31

## Context

*Instrumentos, salas e planos* and *Dados da escola* are the administrator's. Two of the three switches of the school group stayed "em breve" after [ADR 0066](0066-teacher-finance-permissions.md): `catalog_manage` and `school_edit`. The third, `teachers_manage`, opens teachers' pay and logins and has its own decision.

## Decision

Superseded in part: the `catalog_manage` bullets below no longer apply, see [ADR 0069](0069-catalog-owner-only.md).

- With `catalog_manage` (off by default) a teacher creates, edits and deletes instruments, rooms and plans. Migration 0040 adds the three policies per table (insert, update, delete) for a teacher with the switch, always inside their own school, so a row cannot be moved to another school. Deleting something in use still fails on the foreign keys, which run regardless of RLS, and the API answers as it does for the administrator (but see the instruments below). A teacher already reads the prices of the plans (the policy is older and `enrollment_fee_view` does not cover it); the switch lets them change them, and the hint on the permissions screen says so.
- The catalog screen shows a teacher only the three lists. The students-per-instrument, seats-per-room and enrollments-per-plan figures come from the enrollments, slots and teachers lists, which a teacher does not read, so they are not loaded.
- With `school_edit` (off by default) a teacher reads and saves the school's name, city, phone and accent color, and sends or removes the logo. The school is written through `ServiceDatabase.run` ([ADR 0045](0045-creating-a-school.md)), so the rule lives only in `SchoolService`. A teacher saves through their own endpoint, `PUT /school/profile`, which carries only those four fields and updates only those columns, so it can never overwrite the CNPJ, the Pix key or the default payout percentage; the full `PUT /school` stays with the administrator. `GET /school` for a teacher comes without the CNPJ and the Pix key and with the percentage 0, and the site hides those three fields.
- Deleting an instrument that teachers teach is refused to a teacher (409): the link `teacher_instruments` goes away by cascade, which RLS does not check, and that belongs to `teachers_manage`. Any other use still fails on the foreign keys.
- `catalog_manage` and `school_edit` become `available` in `Permission`.

## Consequences

- Without a database policy for `schools`, the direct Supabase path stays closed for a teacher's writes; only the API changes the school, as before. A teacher can still read the `schools` row (CNPJ, Pix key, default payout) straight from Supabase through `member_read_school`, until ADR 0033's last step.
- A teacher with `catalog_manage` can raise or lower the price of new enrollments, because the plan price is copied to a new enrollment ([ADR 0062](0062-teacher-enrollment-permissions.md)); the administrator decides to hand that over by turning the switch on.
- `teachers_manage` stays "em breve".
