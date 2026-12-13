# 0037. The API's error messages are shown to users as they come

- Status: Accepted
- Date: 2026-12-13

## Context

The app now calls our API (ADR 0033), starting with `GET /me` on the home screen. ADR 0018 says every error reaches the
user through one helper, `friendlyError`, and that the Portuguese messages raised by our SQL pass through unchanged.
It covers SQL and Supabase only. As rules move to the API, the API will refuse requests for business reasons
(a full slot, a lesson already marked), and the app needs to know which text to show.

## Decision

- When the API refuses a request with a 4xx answer, its JSON has a `message` in Brazilian Portuguese, written for the user,
  and `friendlyError` shows it as is.
- 401 and 403 always get the app's own texts (session expired, no permission), whatever `message` says.
- An empty `message`, a 404 without one and any 5xx get the app's own texts.
- The API never turns on `server.error.include-message`, and never puts an internal exception's text in `message`.

## Consequences

- Each new endpoint writes its refusals in Portuguese, the same way the SQL functions do, and its tests check the `message`.
- The app needs no table of API error codes: new refusals show up without an app release.
- A careless `message` (English, technical, or leaking internals) would reach users, so code review checks every one.
