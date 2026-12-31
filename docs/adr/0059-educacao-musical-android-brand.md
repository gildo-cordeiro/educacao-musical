# 0059. The Android app is Educação Musical's too

- Status: Accepted
- Date: 2026-12-31

## Context

The site already wears the Educação Musical brand ([ADR 0054](0054-educacao-musical-web-brand.md)), but the Flutter app, the Android APK and the web build still said Notare in the name, the login, the icons, the notification title and the application id (`br.app.notare`, [ADR 0046](0046-neutral-brand-and-school-logo.md)). Nobody uses the app yet, so changing the id now costs no one a reinstall.

## Decision

- Name "Educação Musical" in the Android label, the iOS display name, the app title, `index.html`, `manifest.json` and the push notification's default title.
- The login screen shows the original logo (`assets/images/logo.jpg`, black background) in a rounded card instead of the "Notare" wordmark. The dark black and gold theme ([ADR 0016](0016-palco-look.md)) doesn't change.
- Icons (Android launcher, iOS, favicon, PWA, Apple touch icon) are the gold guitar pick on black `#0a0a0a`, cut from the original logo; the maskable ones keep it inside the safe zone.
- Application id `br.com.educacaomusical` on Android (`applicationId`, `namespace`, the `MainActivity` package) and iOS (bundle id). It replaces `br.app.notare`, so the old app must be uninstalled before installing this one.

## Consequences

- ADR 0046's name, login and icon decisions are superseded; what it says about the school's logo in the database stays.
- Whoever installed a build with the old id has two apps until they remove the old one.
- The Dart package name (`escola_musica`) stays internal.
