# 0034. The API is organized by business area, with plain SQL and no hexagonal layers

- Status: Proposed
- Date: 2026-12-12

## Context

ADR 0033 moves the business rules from SQL functions and triggers into our own API, one module at a time.
Before the first module moves, the API needs a shape that keeps each module easy to find, test and change.
One person maintains the project. The database (PostgreSQL on Supabase) and the framework (Spring Boot)
are not expected to change.

The common choices were:

- **Layers across the whole API** (one `controllers` package, one `services`, one `repositories`): simple, but a change
  to one module touches files spread over the whole tree.
- **Hexagonal (ports and adapters) or clean architecture**: interfaces between the domain and the database or the
  framework so either can be swapped. That buys nothing here, since neither will be swapped, and costs an interface
  and an adapter for every query.
- **One package per business area**, with the same few layers inside each.

The data access could be JPA (Hibernate) or plain SQL. Every query has to run inside `UserDatabase.asUser`, in a
transaction as the `authenticated` role, so RLS still applies (ADR 0033), and the SQL functions being replaced are
already written as SQL.

## Decision

- **One package per business area** under `br.com.escolamusica.api`, named in English (ADR 0007):
  `enrollments` (students and enrollments), `lessons` (weekly slots, daily lessons, attendance, makeups),
  `billing` (invoices and payments), `payouts`, `teachers` (including invites), `catalog`, `leads` and `reports`.
  The list grows as modules move. Code used by every area (token check, `UserDatabase`, configuration, error
  handling) stays in the root package.
- **Three layers inside each area**:
  - **Controller**: HTTP only. Reads the request, passes the token and the input to the service, and turns the
    result into the response. No rules.
  - **Service**: the business rules and validations, including those that today are triggers, SQL functions and
    check constraints. Each use case runs in one `UserDatabase.asUser` transaction and hands its `JdbcClient` to the
    repositories. A service may call another area's service, never another area's repository.
  - **Repository**: SQL with `JdbcClient`, one method per query. No rules.
- **Plain SQL, no JPA.** Queries are written by hand, so RLS, the role switch and the pooler in transaction mode
  (no prepared statements kept) behave predictably, and the SQL functions being moved can be carried over almost
  line by line.
- **Rule violations** return a 4xx response with a message in Brazilian Portuguese, as the database's error messages
  do today (ADR 0007).
- **Tests go through HTTP against the real database**, built from `supabase/migrations/` in Docker as the API tests
  already do. Repositories are not mocked: the query and the rule are tested together.
- **What stays in the database** for good, as the barrier that holds even when two requests arrive at the same time
  or the API has a bug: foreign keys, unique indexes, the exclusion constraints that stop two classes in the same
  room or with the same teacher at the same time. Check constraints move to the services with the other
  validations, and the migration that drops each one goes in the same pull request as the code that replaces it, and only once the app writes that table through the API
  (ADR 0033, step 2).

This changes ADR 0033 in one point: check constraints no longer stay in the database (and ADR 0035 later removes
RLS too).

## Consequences

- A module's code lives in one folder, so moving a module from SQL to Kotlin is one folder and one migration.
- No interfaces to keep in step with their single implementation.
- Rules are written and tested in Kotlin; only what the database alone can guarantee under concurrent requests stays
  there.
- With check constraints gone, a value written outside the API (a manual change in the Supabase dashboard, or, until
  ADR 0033's last step removes direct access, a signed-in user calling Supabase's REST API) is no longer checked by
  the database.
- If the database or the framework ever had to change, the repositories and controllers would be rewritten by hand.
