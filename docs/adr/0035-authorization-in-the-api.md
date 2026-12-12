# 0035. Authorization moves to the API; RLS policies are dropped at the end of the migration

- Status: Proposed
- Date: 2026-12-12

## Context

Today the database decides who sees and changes what: about 35 RLS policies, two teacher views and the checks inside
`security definer` functions (ADR 0004). ADRs 0033 and 0034 move the business rules and validations into the API, and
kept RLS as a second barrier: the API runs each request as the signed-in user, so a service that forgot to filter by
teacher still could not return another teacher's data.

Keeping both means writing every access rule twice, once as a policy in SQL and once in the service, and keeping the
two in step. The project owner chose to have one place for authorization, the API, and accept losing the second
barrier.

## Decision

- **Nothing changes until ADR 0033's last step.** While the app can still reach the tables through Supabase's REST
  API, RLS and its policies are the only protection on that path. Until then, new tables still get RLS and policies,
  and the API keeps running requests through `UserDatabase.asUser`.
- **Authorization moves with each module.** When a module moves to the API (ADR 0033, step 3), its service checks who
  the caller is (owner or teacher, from `profiles`) and what they may do, and its queries take the caller's id to
  return only their rows. Teachers never get finances, fees, CPF or another teacher's data. Responses carry only the
  fields the caller may see.
- **The access matrix moves too.** Each endpoint gets API tests for what an owner, a teacher and another teacher can
  read and change, covering what `supabase/tests/access_rules_test.sql` covers today for that module.
- **At ADR 0033's last step**, in the same migration that removes direct access through Supabase's REST API:
  - The API connects with a database role of its own that bypasses RLS and has only the grants it needs, never the
    `postgres` superuser.
  - The RLS policies, the teacher views and the caller checks in `security definer` functions are dropped.
  - RLS stays enabled on every table with no policies left, so `anon` and `authenticated` read and change nothing;
    only roles that bypass RLS (the API's, `service_role`, `postgres`) reach the tables.
  - `UserDatabase.asUser` gives way to a plain transaction; services get the caller from the checked token.
- **The Edge Functions** (`invite-teacher`, `push-notifications`) and the daily-summary workflow rely on the caller's
  token and SQL functions today. They move to the API, or call it, before that last step.

This supersedes ADR 0004 once ADR 0033's last step is done, changes ADRs 0033 and 0034 in one point (RLS no longer
stays in the database for good), and drops the teacher views of ADR 0024; the rule they enforce (no fee or CPF for
teachers) moves to the API.

## Consequences

- Each access rule is written once, in Kotlin, next to the rule it protects, and tested through HTTP.
- No second barrier: a query that forgets to filter by the caller leaks data. Every new endpoint needs access tests,
  and code review checks the filter.
- The database still holds foreign keys, unique indexes and the exclusion constraints (ADR 0034).
- A connection with the API's role reads everything, so its password is as sensitive as the database's.
