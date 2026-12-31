---
name: music-school-api
description: Implements and maintains the school's own API in apps/api (Kotlin, Spring Boot 3, plain SQL, Supabase token, Cloud Run). Use when adding or changing endpoints, services, repositories, DTOs, errors, authorization, jobs or the API deploy.
---

# Music school API (apps/api)

Read the root `CLAUDE.md` first: it wins over this skill. Endpoints, code map and the reasons behind the
choices are in `apps/api/README.md`; deploy in `apps/api/docs/deploy.md`; decisions in `docs/adr/` (0033, 0034, 0035, 0040, 0042, 0049, 0050).

## Before writing code

1. Never start an issue unless Gildo asks. Propose a short plan and wait.
2. Free plans only. No paid service or dependency.
3. A new architecture decision gets an ADR in `docs/adr/` in the same PR.
4. Rules belong in the API, never in new database triggers or check constraints (ADR 0033). Schema changes are a new numbered file in `supabase/migrations/`; the API never runs migrations.

## Where code goes

One package per business area under `br.com.escolamusica.api` (`invoices`, `payouts`, `slots`, ...), each with controller, service, repository and `dto/` (ADR 0034). Shared foundation in `shared/` (ADR 0040).

- Controller: HTTP only. `@Valid @RequestBody`, a `UserToken` parameter (never `Jwt`), one service call, a response DTO back.
- Service: one `db.asUser(token) { sql -> ... }` per use case, checks `sql.caller` (role and school), applies the rules, refuses with an `ApiException` subclass and a Portuguese message. Calls its own area's repository; another area only through its service.
- Repository: plain SQL through the `UserSql` it receives as first parameter, explicit row mapping. No rules, no JPA, no Spring Data, never a `JdbcClient`.
- Every query filters by `sql.caller.schoolId` as well as through RLS, so an id from another school answers 404.
- Writes RLS forbids to every login (creating a school, opening a day for a teacher) use `ServiceDatabase.run`, only in the caller's school, and the reason goes in the ADR (0045).

## Kotlin rules

- Never `!!`. A request field that Bean Validation requires is declared non-null with a neutral default (`val name: String = ""` with `@field:NotBlank(message = "Informe o nome.")`), so a missing field still gets the Portuguese 400.
- Every constraint sets its own Portuguese `message` and uses the `@field:` target.
- `val` by default, constructor injection, response DTOs with a `toResponse()` from the domain class.
- No comments in code. The why goes in the docs (`apps/api/README.md` or an ADR).
- Money as `BigDecimal` or cents, never `Double`.

## Authorization

Role comes from `X-Role` and `user_roles` through `sql.caller`; the school always comes from the login, never from the request. `requireOwner()` gives teachers 403. Every endpoint gets access tests: owner, teacher, another teacher, and the other school's owner reading, creating, changing and deleting nothing (ADR 0035, 0042).

## Errors

Only `ErrorHandler` builds error answers: `{"message": "..."}` in Portuguese. Controllers never have their own `@ExceptionHandler`. A 500 has an empty message and is logged. Database errors are translated as the README describes.

## Tests

HTTP tests per endpoint with each role plus each refusal's `message`; unit tests for rules that need no database. `ApiTestBase` builds the database from `supabase/`, so a migration used by the endpoint must exist there. `./gradlew build` needs Docker.

## Closing the task

1. Branch from an up-to-date `main`, named `type/issue-number-short-description-in-english`; reference the issue in commits.
2. `cd apps/api && ./gradlew build`. Report the real result; if it did not run, say so.
3. Update the endpoint table and the code map in `apps/api/README.md`.
4. Review agents `code-reviewer` and `docs-reviewer` only for big changes (architecture, migrations with business rules, many areas).
5. Push, open the PR (template, pt-BR) and merge it when its checks are green, then tell Gildo (CLAUDE.md, Workflow).
