# 0040. Shared foundation of the API: caller, user transaction, errors and DTOs

- Status: Accepted
- Date: 2026-12-13

## Context

ADR 0034 set the API's shape (one package per business area, controller, service and repository, plain SQL). The
only endpoint, `GET /me`, had just been split into controller, service and repository (#77), but the pieces every
module will need were missing:

- No central error handling. A `raise exception` from our SQL or a refused rule became a 500, not the 4xx with a
  Portuguese `message` that ADR 0037 promises.
- No request validation.
- Services received Spring Security's `Jwt` and had no way to know whether the caller was the owner or a teacher,
  which ADR 0035 needs.
- The row read from the database was also the JSON answer, and roles were plain strings.
- Repositories took a bare `JdbcClient`. Any `JdbcClient` would do, including the injected one, which runs as
  `postgres` and skips RLS.
- Security, database and configuration code sat together in the root package.

These have to be settled before the first real module moves (#99 or #101).

## Decision

This changes ADR 0034 in two points: shared code lives in `shared/` instead of the root package, and services hand
repositories a `UserSql` instead of a `JdbcClient`. Its layers and its other rules stay.

- **Packages.** Code shared by every area lives in `shared/`: `shared/security` (token check, `UserToken`, `Caller`,
  `Role`), `shared/database` (`UserDatabase`, `UserSql`) and `shared/web` (errors, MVC configuration). Each area has
  `XController`, `XService`, `XRepository`, its domain classes, and `dto/` for request and response classes.
- **`UserToken` instead of `Jwt`.** Controllers declare a `UserToken` parameter (the checked token's user id and
  claims), filled in by an argument resolver, and pass it to the service. Nothing outside `shared/security` sees `Jwt`.
  The token's `sub` must be a UUID, or the request gets 401.
- **`UserSql`, the only way to query.** `UserDatabase.asUser(token) { sql -> ... }` hands the work a `UserSql`, and
  repository methods take a `UserSql`, never a `JdbcClient`. A repository can't be called outside a user transaction
  without going out of its way, and a `UserSql` refuses to query once its transaction has ended, so every query runs
  as the signed-in user with RLS.
- **`Caller`.** `sql.caller` reads the caller's id, role and school from `profiles`, in the same transaction, the
  first time a service asks for it; a login without a profile gets 403. Services check roles with it (`caller.requireOwner()`, ADR 0035). It is read inside
  the transaction rather than when the request arrives, so there is one transaction and no extra round trip to the
  database on endpoints that don't need it.
- **Errors.** Services refuse with `ApiException` subclasses: `NotFoundException` (404), `ForbiddenException` (403),
  `ConflictException` (409) and `BusinessRuleException` (422), each with a message in Portuguese. The app shows its
  own permission text on 403 whatever the `message` says (ADR 0037); a 403 still gets one, for logs and tests. One
  `@RestControllerAdvice` turns them into `{"message": "..."}`. It also translates database errors the way the app's
  `friendlyError` does: our `raise exception` (P0001) passes through as 422, and unique, foreign key, not null, check,
  exclusion and RLS violations get fixed Portuguese texts. Validation errors answer 400 with the constraint's message;
  an unreadable body or a path or query value of the wrong type, 400 with a fixed text. Spring's own errors (unknown path, wrong method) keep their status with an
  empty `message`; anything else is logged and answers 500 with an empty `message`.
- **Validation.** Request DTOs use Bean Validation (`@field:NotBlank(message = "...")` and so on, with `@Valid` in
  the controller). Every constraint sets its own Portuguese `message`, since the defaults are in English. Rules that
  need the database or more than one field stay in the service.
- **DTOs.** Repositories return domain classes (`Profile`, with `Role` as an enum); controllers return response DTOs,
  mapped by a `toResponse()` next to the DTO. The JSON is the contract with the app, so a column rename doesn't change it.
- **Tests.** Per area, HTTP tests against the real database (ADR 0034) with the access matrix: owner, teacher and
  another teacher (ADR 0035). Rules that need no database, like `Caller.requireOwner`, get plain unit tests.

## Consequences

- A new module starts from a known shape: DTOs in, `UserToken` to the service, `asUser` with `UserSql` to the
  repositories, `ApiException` out.
- Errors reach the app in Portuguese without each endpoint handling them.
- `GET /profile` (formerly `GET /me`, which still answers) now answers 404 with a `message` when the login has no profile, instead of an empty body.
- `postgresql` is now a compile dependency, to read the SQLSTATE and the server's message from `PSQLException`.
- A login will be able to hold several roles and pick one when it signs in, without adding up their permissions
  (#110). The chosen role will then come with the request, next to the token, and `sql.caller` will read that role
  instead of the only one in `profiles`; services keep checking `caller.role` as they do now.
- At ADR 0033's last step (ADR 0035), when `asUser` gives way to a plain transaction, `UserSql` and `Caller` keep their place:
  only how the transaction starts and how the caller is read change.
