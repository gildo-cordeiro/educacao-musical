# 0052. Notare web visual identity: Partitura

- Status: Superseded by 0054
- Date: 2026-12-30

## Context

The React site (ADR 0051) is called Notare and needs its own logo and look. The Flutter app keeps the dark Palco theme (ADR 0016). Gildo compared three directions on the monthly invoices screen (Palco, Partitura, Frequência) and chose Partitura.

## Decision

- Light theme: cream background `#f6f1e7`, ink `#17130e`, cards `#fffdf8` with 1.5px ink borders. Only `apps/web/src/index.css` defines colors, as Tailwind tokens.
- Fonts: Fraunces for headlines, Inter for text, loaded from Google Fonts in `index.html`.
- Logo: five rounded sound bars, the middle one in the accent color, with the lowercase "notare" wordmark in Inter semibold (`src/components/Logo.tsx`, `public/favicon.svg`, app icons). Chosen by Gildo among six options after the first "N with a note" logo was rejected.
- The accent color is the `--color-accent` token, so each school can choose its own later (multi-school plan, issues #75 to #90). Text never uses the accent; it only fills buttons and highlights, with ink text on top.

## Consequences

The web site and the Android app look different on purpose until Gildo decides otherwise. The Android launcher icon and the web icons use the same sound-bars mark.
