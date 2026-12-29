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
- Invoices of the month (`GET /invoices?month=`), read only for now.
- `src/api/apiClient.ts` shows the `message` of a 4xx as is and its own text for 401, 403, 5xx and network failures (ADR 0037).

## Rules

Data only through the API; `supabase-js` is used for login only. Colors only from the tokens in `src/index.css`. No comments in code. Everything added or edited opens in a modal (when forms arrive).

## Publishing

Not published yet. The deploy will go to its own Cloudflare Pages project, and its address must be added to `cors.allowed-origins` of the API (`apps/api/docs/deploy.md`). The Flutter site keeps being served from `educacao-musical.pages.dev` until the switch.
