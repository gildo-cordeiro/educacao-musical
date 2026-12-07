# 0016. "Palco" look: gold glow, glass surfaces and the Outfit font

- Status: Accepted
- Date: 2026-12-07

## Context

ADR 0012 gave the app the logo's colors, but the screens still looked flat: plain black pages, default
Material lists with dividers and the default font. Gildo found it lifeless and not modern. He compared three
mockups (dark with glow, light, and bold gold) and chose the dark one with glow, called "Palco" (stage).

## Decision

- Keep ADR 0012 (one dark theme, colors only in `lib/theme.dart`, contrast tests) and add on top of it:
- Every page sits on `GlowBackground`: black with a soft gold light from the top right. A custom
  `PageTransitionsBuilder` in the theme wraps each route with it, so screens get it without code and pages stay
  opaque during transitions. Scaffolds and app bars are transparent.
- Cards, list rows and text fields use a "glass" surface: white at 6% with a 12% white border, rounded
  (14 to 16 px). List screens separate rows with spacing instead of dividers.
- Selected chips (and other `secondaryContainer` parts) are filled with gold and black text, replacing dark gold.
- Font: Outfit (SIL Open Font License, `assets/fonts/OFL.txt`), bundled as Regular, SemiBold and Bold files
  so it works offline.
- The home screen shows the menu as a grid of glass tiles with gold icons instead of a plain list.

## Consequences

- The app matches the chosen mockups with changes almost only in `lib/theme.dart`; new screens get the look for free.
- `test/theme_test.dart` also checks text contrast on glass over both the black and the glow, and that pages
  are drawn on the glow.
- A `ListTile` inside a dialog or bottom sheet also gets the glass fill; override it with `ListTileTheme.merge`
  there (as in the lead result sheet).
- Dashboard numbers and a bottom navigation bar from the mockups are left for when the schedule and finance
  screens exist.
