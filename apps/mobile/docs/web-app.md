# Web app (iPhone)

> Retired on 2026-12-30: `https://educacao-musical.pages.dev` now serves the React site from `apps/web/` ([ADR 0051](../../../docs/adr/0051-react-web-app.md), [apps/web/README.md](../../web/README.md)). The Flutter web build is no longer published by any workflow; this page describes how it worked, for the record and for a rollback.

The school's owner uses an iPhone, and the Android APK doesn't install there. The same Flutter app is also built for the web
and published as a site. On the iPhone, Safari's **Adicionar à Tela de Início** turns it into an icon that opens full screen,
like an installed app, with the school's logo. The decision is in [ADR 0029](../../../docs/adr/0029-web-app-on-cloudflare-pages.md).

## How it works

The `web` job of [.github/workflows/deploy.yml](../../../.github/workflows/deploy.yml) runs when a change to the app
(`apps/mobile/` code: `lib/`, `web/`, `assets/`, `pubspec.*`) is merged into `main`. It builds the web version with the same Supabase URL,
publishable key and API address (`API_URL`) as the APK and uploads it to **Cloudflare Pages**, a free static host. A run takes about 5 minutes.
It waits for the migrations and the API of the same merge ([ADR 0048](../../../docs/adr/0048-deploys-in-one-ordered-workflow.md)).
It can also be started by hand: **Actions > Deploy > Run workflow** (on `main`), target `web`.

The address is `https://educacao-musical.pages.dev`. If Cloudflare already had a site with that name, it adds a few letters to
the end: the run's summary and Cloudflare (**Workers & Pages > educacao-musical**) show the real address.

GitHub Pages wasn't used because the repository was private at the time, and GitHub Pages for private repositories needs a paid plan.

## One-time setup

Without these two secrets the `web` job fails at the publish step. The first publish creates the Cloudflare Pages project by itself.

1. Create a free account at https://dash.cloudflare.com/sign-up and confirm the e-mail. No domain or card is needed.
2. **Account ID**: after logging in, the browser's address starts with `https://dash.cloudflare.com/` followed by a
   32-character code of letters and numbers: that code is the account ID. It is also on **Account home**, in the **⋯** menu
   next to the account name, **Copy account ID**.
3. **API token**: click the person icon (top right) > **My Profile > API Tokens > Create Token**. Under
   **Custom token**, **Get started**:
   - **Token name**: `github-escola-musica`
   - **Permissions**: `Account` · `Cloudflare Pages` · `Edit`
   - **Account Resources**: `Include` · your account (often named "<your e-mail>'s Account")

   Leave the other fields as they are. **Continue to summary > Create Token**, and copy the token (it is shown only once).
4. On GitHub, open the repository > **Settings > Secrets and variables > Actions > New repository secret**, twice:
   - `CLOUDFLARE_API_TOKEN`: the token from step 3.
   - `CLOUDFLARE_ACCOUNT_ID`: the code from step 2.

   The `SUPABASE_PUBLISHABLE_KEY` secret from the APK ([android-apk.md](android-apk.md)) is reused.
5. If the secrets were added after the merge: **Actions > Deploy > Run workflow**, branch `main`, target `web`. When it is green,
   the address is in the run's summary.

In Supabase, **Esqueci a senha** e-mails a link that opens the web app: set **Site URL** and **Redirect URLs** to this
address ([production.md](../../../docs/production.md), ADR 0043). Supabase and the API accept calls
from any site. Sign-up is on, with e-mail confirmation ([edge-functions.md](../../../docs/edge-functions.md#2-sign-up-adr-0045), ADR 0045); a login without a school sees no data.

Our API (`apps/api/`) accepts browser calls only from the sites in its CORS list, by default `https://educacao-musical.pages.dev`.
If the real address is different (see above), add it to the default of `cors.allowed-origins` in
`apps/api/src/main/resources/application.yml` and merge. Setting `CORS_ALLOWED_ORIGINS` by hand in Cloud Run doesn't last: each
deploy sets the service's environment variables again.

## Installing on the iPhone

1. Open the address in **Safari**.
2. Tap the **Share** button (square with an arrow), scroll down, tap **Adicionar à Tela de Início**, then **Adicionar**.
3. Open it from the new **Educação Musical** icon and log in. The icon keeps its own login, separate from Safari.

It also works in a computer's browser, and on Android as a site (teachers keep using the APK).

## Updating

After a merge into `main`, the site changes when the run finishes. On the iPhone, close the app (swipe it away in the app switcher)
and open it again to load the new version. If the old version still shows, open it once more; as a last resort,
remove the icon and add it again from Safari.

## Differences from the Android app

- WhatsApp buttons open WhatsApp, sometimes through a Safari page first.
- Being a site, it needs internet to open (the Android app needs it too, to reach Supabase).
- Notifications work only here, not in the APK yet: the owner's daily money summary ([notifications.md](../../../docs/notifications.md)).
