# 0005. Business rules in the database

- Status: Accepted
- Date: 2026-12-06

## Context

Some rules must never be broken, whatever screen or device changes the data:
no double-booked rooms or teachers, a teacher payout for each paid fee, and old fees that
don't change when prices go up.

## Decision

Keep these rules in PostgreSQL:

- **No double booking**: exclusion constraints on `horarios` over (room, weekday, time range)
  and (teacher, weekday, time range), using `btree_gist`.
- **Payout on payment**: a trigger on `mensalidades` creates a `repasses` row with the teacher's
  percentage when a fee becomes paid, and deletes it (if not yet paid out) when un-paid.
- **Monthly fees**: `gerar_mensalidades(month)` creates fees for active enrollments; due day falls
  back to the month's last day.
- **Overdue is computed**, not stored: view `mensalidades_situacao`.
- **Price is frozen** in `matriculas.valor_mensal` and copied to each fee.

## Consequences

- The app stays simple, and data stays consistent across devices.
- Errors from these rules reach the app as database errors and must be shown in plain Portuguese.
- Logic is split between Dart and SQL; SQL changes need a new migration file.
