# 0029. A web version for iPhones, published to Cloudflare Pages

- Status: Proposed
- Date: 2026-12-07

## Context

The school's owner uses an iPhone. The app is only distributed as an Android APK (ADR 0014), and publishing to the App Store
needs a paid Apple developer account and a Mac. Flutter also builds for the web, and iPhones can add a site to the home screen,
where it opens full screen like an app (and, from iOS 16.4, can receive push notifications).
The repository is private, so GitHub Pages would need a paid GitHub plan.

## Decision

- The app is also built for the web (`flutter build web`) and published to Cloudflare Pages (free plan) by the
  `web-app.yml` workflow, whenever app code (`lib/`, `web/`, `assets/`, `pubspec.*`) is merged into `main`, or by hand on `main`.
  Other branches aren't published, since a preview would be public too.
- It uses the same Supabase URL and publishable key as the APK. The publishable key is public by design; data stays
  protected by RLS (ADR 0004) and public sign-up stays off.
- `web/manifest.json` and `web/index.html` make it installable: standalone display, the school's name, black theme,
  and icons cut from the logo, including an `apple-touch-icon` for the iPhone.
- Flutter's own service worker is deprecated and only removes itself, so `web/flutter_bootstrap.js` doesn't register it
  (it registers the app's own `sw.js` for notifications instead, ADR 0030).
  CanvasKit is served by the site itself instead of Google's CDN.
- Without the Cloudflare secrets, the workflow skips publishing with a warning, so merges don't fail before setup.

Setup and installing on the phone: [apps/mobile/docs/web-app.md](../../apps/mobile/docs/web-app.md).

## Consequences

- The owner gets the same app on the iPhone with no store and no Mac, updated on every merge.
- Each publishing run spends about 5 minutes of GitHub Actions; a newer merge cancels an older run.
- Anyone with the address sees the login page. Without a login, the database returns nothing.
- Some phone-only features differ: system bar styling is ignored, and push notifications need their own work (ADR 0030).
- Teachers keep the Android APK; the web version works for them too if ever needed.
