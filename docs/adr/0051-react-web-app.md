# 0051. React web app in apps/web

- Status: Accepted
- Date: 2026-12-29

## Context

The owner uses the school's app on an iPhone through the Flutter web build (ADR 0029). Gildo wants the web version in React, like his Spendly repository, and the web to read and write only through our API (ADR 0033).

## Decision

- `apps/web` (the site is called Notare): React, TypeScript `strict`, Vite, React Router, Tailwind CSS v4 and Vitest, as in Spendly. The Android app stays in Flutter.
- Login is Supabase's (`supabase-js`, publishable key only). All data goes through the API with the access token as a bearer and `X-Role`. Reads that still go straight to Supabase in the Flutter app need read endpoints in the API before their React screens.
- Screens in this order: login and invoices, payouts, students and enrollments, agenda and slots, the other registers, school settings and Web Push.
- The React app is published to its own Cloudflare Pages project. The Flutter site stays at `educacao-musical.pages.dev` until the essential screens and notifications exist; at the switch everyone logs in again and enables the notifications again.

## Consequences

- The API's CORS list gets the new address before the first publish.
- At the switch the `web` job of `deploy.yml` is removed and ADR 0029 is marked superseded.

## Update (2026-12-30)

The switch happened: `educacao-musical.pages.dev` now serves the React site and the `web` job (Flutter web) was removed from `deploy.yml`. The `sw.js` stayed at the same path, so existing notification subscriptions keep working. The last Flutter deployment (commit `11e09b3`) stays in Cloudflare Pages for a one-click rollback. The `notare` project keeps receiving the same build for tests.
