---
name: music-school-web
description: Plans and builds the React web app (apps/web) that replaces the Flutter web build for the owner's iPhone. Use when working on apps/web, the React migration, its Cloudflare Pages deploy or Web Push.
---

# Music school web app (apps/web, React)

Status: proposed, not approved. Do not create `apps/web` or any screen until Gildo approves the plan and an issue exists. Until then the site is the Flutter web build (`apps/mobile/docs/web-app.md`, ADR 0029) and keeps running. The Android app stays in Flutter. Read the root `CLAUDE.md` first: it wins over this skill.

The pattern comes from Gildo's `spendly` repo (`apps/web`); this repo has its own differences below.

## Stack (same as spendly)

React and TypeScript `strict`, Vite, React Router, Tailwind CSS v4 with shadcn-style components in `src/components/ui`, `lucide-react`, Vitest, oxlint. No `any`, no `@ts-ignore`. Each page has a gateway that talks to the API. Adding a library needs a reason and an ADR.

## Differences from spendly

- Login is Supabase's, not our own. The page signs in with `supabase-js` (publishable key only), keeps the access token in memory and sends it as a bearer to our API, with `X-Role` for the active role (ADR 0042).
- The API is on another site, so either a Cloudflare Pages Function proxies `/v1` or the API's CORS list (`cors.allowed-origins`) gets the new address; choose one in an ADR.
- Reads and writes go only through our API (Gildo, 2026-12-29). Screens whose data is still read directly from Supabase wait for their read endpoints in the API; the web never uses `supabase-js` for data, only for login.
- Business rules stay in the API; the web only displays, filters and validates format. Money in cents or the contract's type, formatted with `Intl.NumberFormat('pt-BR', ...)`.

## UI rules carried over

- Everything added or edited opens in a modal (spendly's `DetailsModal`); no inline forms. Confirmations are the exception.
- Colors only from design tokens in `src/index.css`, mirroring `lib/theme.dart` (gold, black, white and silver); no loose hex. The school's accent color (ADR 0047) is applied through a token.
- Visible text in Brazilian Portuguese, code in English, no comments in code.
- Accessibility: semantic HTML, keyboard navigation, visible focus, `prefers-reduced-motion`.

## Notifications

The daily money summary is Web Push (VAPID, ADR 0030 and 0049): a service worker, `GET /push/public-key` and `PUT /push/subscription`. Moving the site means the iPhone icon needs a new login and a new subscription; plan for it.

## Deploy

A `web.yml` workflow with path filters (lint, typecheck, test, build) publishes to Cloudflare Pages. Build the React app in a separate Pages project first and switch the address only after Gildo tests it. When the switch happens, remove the `web` job from `deploy.yml` and update `docs/`, `CLAUDE.md` and the ADR.

## Closing the task

1. Branch `type/issue-number-short-description-in-english`, pt-BR PR.
2. In `apps/web`: `npm run lint`, `npm run typecheck`, `npm test`, `npm run build`. Report real results.
3. Push, open the PR and merge it when its checks are green, then tell Gildo (CLAUDE.md, Workflow).
