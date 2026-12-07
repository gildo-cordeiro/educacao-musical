# 0018. Errors are translated to Portuguese in one app helper

- Status: Accepted
- Date: 2026-12-07

## Context

Database errors (unique keys, exclusion constraints, RLS refusals) reached the user as raw
English Postgres messages, or as a single "check your internet" text for every failure,
even when the internet was fine (issue #18).

## Decision

Every screen shows errors through `friendlyError` / `showError` / `LoadError` in `lib/utils.dart`, which picks
the message in this order:

1. Network failures (`ClientException`, `TimeoutException`, `AuthRetryableFetchException`) say
   "Sem conexão" and offer "Tentar de novo".
2. Messages raised by our own SQL (`P0001`) pass through, since they are already in Portuguese (ADR 0005).
3. Known constraint names map to a specific message.
4. Otherwise the SQLSTATE or PostgREST code picks a general message (duplicate, in use, permission, session expired…).
5. Anything else shows a generic message, and the details go to the debug log.

`http` became a direct dependency (it already came with `supabase_flutter`) only to recognize `ClientException`,
which is how both Android socket errors and failed browser requests arrive.

## Consequences

- A new named constraint needs an entry in `_constraintMessages`, or the SQL raises its own Portuguese message.
  Those names must match the migrations.
- Unknown errors are only visible in the debug log, not to the user.
