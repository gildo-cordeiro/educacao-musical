# 0016. "Palco" look: gold glow, glass surfaces and the Outfit font

- Status: Accepted
- Date: 2026-12-07

## Context

ADR 0012 gave the app the logo's colors, but the screens still looked flat: plain black pages, default
Material lists with dividers and the default font. Gildo found it lifeless and not modern. He compared three
mockups (dark with glow, light, and bold gold) and chose the dark one with glow, called "Palco" (stage).

## Decision

ADR 0012 still holds (one dark theme, colors only in `lib/theme.dart`, contrast tests). On top of it:

- Every page sits on `GlowBackground`: black with a soft gold light from the top right. `GlowTransitionsBuilder`
  in the theme wraps each route with it, so screens get it without code and pages stay
  opaque during transitions. It keeps each platform's own transition timing. Don't wrap screens in
  `GlowBackground` or give a Scaffold a background color. Scaffolds and app bars are transparent.
- Cards and text fields use a "glass" surface: white at 6% with a 12% white border, rounded (14 to 16 px).
  List screens put each `ListTile` row in a `Card` and separate rows with spacing instead of dividers.
  The glass is not set on `ListTile` itself, because a tile paints on the nearest `Material` and its fill would
  bleed outside a scrolling list; form tiles stay plain.
- Dialogs and bottom sheets use the raised surface with 24 px corners; buttons are rounded and the main one is 52 px tall.
- Selected chips (and other `secondaryContainer` parts) are filled with gold and black text, replacing dark gold.
- Font: Outfit (SIL Open Font License, `assets/fonts/OFL.txt`), bundled as Regular, SemiBold and Bold files
  so it works offline.
- The home screen shows the menu as a grid of glass tiles with gold icons instead of a plain list.

## Consequences

- The app matches the chosen mockups with changes almost only in `lib/theme.dart`; new screens get the look for free.
- `test/theme_test.dart` also checks text contrast on glass over both the black and the glow, and that pages
  are drawn on the glow.
- Dashboard numbers and a bottom navigation bar from the mockups are left for when the schedule and finance
  screens exist.
