# Music school web app (React)

The site for the owner's iPhone, replacing the Flutter web build step by step ([ADR 0051](../../docs/adr/0051-react-web-app.md), issue #140). The Android app stays in Flutter.

```
cd apps/web && npm ci
cp .env.example .env.local   # Supabase URL, publishable key and API URL
npm run dev
npm run lint && npm run typecheck && npm test && npm run build
```

## What exists

- Login with e-mail or a teacher's phone (Supabase Auth, same rule as the app); the token stays in memory in the Supabase client and goes to our API as a bearer, with `X-Role` from `GET /profile`.
- Invoices of the month and per student (`GET /invoices?month=`, `GET /students/{id}/invoices`), read only. The month's list sorts by clicking the column titles, or with the "Ordenar" select on a phone (default: pending first, oldest due date first) and filters by status, student name, instrument and payment method, all in the browser (`lib/invoiceSummary.ts`); the total under the list follows the filters. A teacher sees only their own students' invoices, without the card fee or school figures, and only with `invoices_view` (ADR 0066).
- `src/api/apiClient.ts` keeps reads for 30 seconds per role and path and clears them on any write, profile switch, sign-out or change of login. The last profile is kept in `localStorage` per login (ADR 0056). Switching profile remounts the screen, and a path the new profile can't open (`canOpen`) goes to its first screen.
- `GET /profile` returns `permissions`; `can(...)` from `useAuth` and the navigation hide the menu entries and buttons a teacher wasn't given. The administrator edits the switches in *Permissões dos professores* (`/permissoes`); teachers read their own payouts in *Meus repasses* (`GET /payouts/mine`) (ADR 0060), and with `payouts_view_others` also *Repasses dos professores* (`GET /payouts`), as totals per teacher (ADR 0066). Switching profile loads the profile again, so the permissions of the previous one are dropped.
- `src/api/apiClient.ts` shows the `message` of a 4xx (and of a 503) as is and its own text for 401, 403, other 5xx and network failures (ADR 0037). `postPublic` calls the few endpoints that need no login.
- **Reajustar mensalidades**: a notice on the *Planos* tab of the catalog, and a modal that also opens after a plan's price changes (`pages/FeeReadjustmentModal.tsx`, grouping in `lib/feeReadjustment.ts`, calls in `pages/enrollmentsGateway.ts`). The enrollment form shows what the plan costs today and **Usar R$ X** ([ADR 0073](../../docs/adr/0073-readjusting-enrollment-fees-when-a-plan-price-changes.md)).
- **Esqueci a senha** (`/esqueci-a-senha`) takes an e-mail or a phone and asks the API for a link; `/redefinir-senha` sets the new password and `/confirmar-email` confirms an e-mail (only after a tap on **Confirmar e-mail**, so mail scanners don't use the link). **Meu perfil** (`/perfil`, open to every role) changes name, phone, e-mail and password, and `EmailNoticeCard` on the home asks phone logins to add an e-mail ([ADR 0072](../../docs/adr/0072-password-recovery-by-e-mail-link.md)).

## Rules

Data only through the API; `supabase-js` is used for login only. Colors only from the tokens in `src/index.css`. The site has one light theme: `dark:` classes from shadcn components only apply under a `.dark` class (`@custom-variant` in `src/index.css`), never from the browser's dark mode, or the active tab and other controls turn dark on dark. No comments in code. Everything added or edited opens in a modal (when forms arrive). On the phone the "add" button is a round `+` (`components/AddButton.tsx`, hidden when the empty-state card already has the button) and each list page keeps `fabClearance` space at its end, so the button never covers the last item. Modals are bottom sheets that follow the on-screen keyboard (`lib/keyboard.ts`, `interactive-widget=resizes-content` in `index.html`) and don't focus a field on touch screens, so the keyboard doesn't open by itself.

Page and row animations use `backwards` fill mode: a finished `transform` would turn the page container into the containing block of `position: fixed`, and the button would scroll with the content.

## Publishing

Published at `https://educacao-musical.pages.dev` (the Flutter web build was retired on 2026-12-30, [ADR 0051](../../docs/adr/0051-react-web-app.md)). The address is in `cors.allowed-origins` of the API (`apps/api/docs/deploy.md`).

## Publishing (Cloudflare Pages)

The `react-web` job of `.github/workflows/deploy.yml` builds `apps/web` and publishes it to the Cloudflare Pages project `educacao-musical` on every merge into `main` that changes `apps/web/` (or by hand: **Actions > Deploy > Run workflow**, target `react`). The same build also goes to the project `notare` (`https://notare-7mk.pages.dev`), kept for tests until it is no longer needed. The job reuses the `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` and `SUPABASE_PUBLISHABLE_KEY` secrets and creates a project on its first run. Both addresses are in the API's `cors.allowed-origins` default (`apps/api/src/main/resources/application.yml`). The password link is e-mailed by our API and opens `/redefinir-senha` on the site, so no Supabase URL setting is needed ([ADR 0072](../../docs/adr/0072-password-recovery-by-e-mail-link.md)).

**Going back to the Flutter site:** in Cloudflare, **Workers & Pages > educacao-musical > Deployments**, choose the last Flutter deployment (commit `11e09b3`) and **Rollback to this deployment**. Or revert the pull request that retired the `web` job; the Flutter build is no longer published by any workflow after that.

To find the real address: the **Published:** line in the run's summary, or Cloudflare **Workers & Pages > notare**. The API's CORS default accepts `https://notare-7mk.pages.dev` and its preview deploys (`https://*.notare-7mk.pages.dev`). A custom domain (`notare.app.br`) can be attached to the project later in Cloudflare; it would also need to join the CORS default.
