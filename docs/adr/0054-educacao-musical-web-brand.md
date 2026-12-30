# 0054. The site is Educação Musical's: black and gold brand

- Status: Accepted
- Date: 2026-12-30

## Context

The site was called Notare, a neutral brand for many schools (ADR 0046, ADR 0052). Gildo decided to build the product only for Educação Musical, so the site wears its name and logo. The style stays (Fraunces and Inter, cards with 1.5px borders, gold highlights); only the logo and the colors change, taken from the school's logo.

## Decision

- Name "Educação Musical" and the original logo (black background, gold guitar pick). The name lives in `apps/web/src/brand.ts`, the images in `apps/web/src/assets/` and `apps/web/public/` (favicon, Apple touch icon, PWA icons, `manifest.webmanifest`).
- The side menu, the top bar on phones and the login background are black (`--color-sidebar` `#0f0e0a`); the content stays light (`#f5f3ec`, cards `#fffefb`). The active menu item is gold with dark text.
- Only `apps/web/src/index.css` defines colors: shadcn variables plus `--color-sidebar`, `--color-sidebar-foreground`, `--color-sidebar-muted`, `--color-sidebar-border`, `--color-accent-strong` (gold text on light). Gold is `#e6b02a`, ink `#14110c`.
- No "by Notare" and no color per school on the site. The school's logo and color in the database and in the API stay as they are.
- ADR 0052 (Notare identity) is superseded. ADR 0046 keeps the application id `br.app.notare` of the Android app, which does not change.

## Consequences

- Changing name, logo or colors again is a change in `brand.ts`, the assets and `index.css`.
- People who had chosen a profile in the old site pick it again once (the local storage key changed).
- The Flutter app keeps its own theme and the Notare name until it is changed in another step.
