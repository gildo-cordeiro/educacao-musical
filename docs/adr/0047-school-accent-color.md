# 0047. Each school picks its accent color

- Status: Accepted
- Date: 2026-12-13

## Context

Issue #82. The app is neutral (ADR 0046) and keeps the gold palette on the dark theme (ADRs 0012 and 0016). A school
should be able to make the app look like its own without leaving the dark theme or breaking readability.

## Decision

- **One column.** `schools.accent_color` (migration 0030), text `#RRGGBB`, null meaning the default gold. The format is
  validated in the API (`SchoolSettingsRequest`, Portuguese message), not with a check constraint (new validations go
  in the service layer). It is saved with the rest of the school's settings (`PUT /school`, administrator only).
- **Everyone sees it.** `GET /school` is administrator only, so the color also comes in `GET /profile` (`accentColor`),
  which every role already loads on the home screen. No extra request.
- **The theme adjusts, it doesn't refuse.** `buildTheme(accent)` in `lib/theme.dart` generates the `ColorScheme` from the
  color. `readableAccent` (`lib/domain/accent.dart`) lightens it, step by step, until it has 4.5:1 contrast on the black
  page and on a glass card over its own glow. `onPrimary` is black or white, whichever reads better; the container is
  darkened until white text reads on it; the page glow is the accent mixed 20% into black (`SchoolGlow`, a
  `ThemeExtension` that `GlowBackground` reads). Without a color, or with the gold, the theme is exactly the old one.
- **A fixed palette in the settings.** The administrator picks one of 12 swatches (`schoolAccentPresets`) instead of
  typing a hex code or using a color wheel, which would need a new package. The API accepts any `#RRGGBB`, so a free
  picker can be added later; the theme already protects readability for any value.
- **Applied live.** `schoolAccent` (`lib/main.dart`) is a `ValueNotifier` that rebuilds the `MaterialApp`'s theme: set
  when the home screen loads the profile and when the settings are saved, cleared on sign-out. The login screen
  always uses the gold.
- Screens still use only `colorScheme`; the swatches in the picker come from `theme.dart`.

## Consequences

- `test/accent_test.dart` checks AA for every swatch and for hard cases (navy, black, white, pure red and green).
- Status and error colors don't follow the accent, so they stay recognizable.
- The first school keeps gold until its administrator picks another color.
