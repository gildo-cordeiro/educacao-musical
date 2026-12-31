# 0012. Dark theme based on the school's logo

- Status: Accepted (selected-chip color superseded, look and feel extended by ADR 0016)
- Date: 2026-12-06

## Context

The school is called "Educação Musical" and its logo is gold on black, with white and silver text.
The app used Flutter's default purple theme, which had nothing to do with the school.

## Decision

- One central `ThemeData` in `lib/theme.dart`, dark only: black background, gold as the main color
  (buttons, focus, highlights), white and silver for text. Brand colors live in `BrandColors`.
- Screens take colors from `Theme.of(context).colorScheme`. Only `lib/theme.dart` defines colors.
- The main text/background pairs in the color scheme must reach WCAG AA contrast (4.5:1), and `outline`
  must reach 3:1 against the background. `test/theme_test.dart` checks these pairs, so a color change that
  breaks contrast fails the tests. Add a pair to the test when a screen uses a new combination.
- Selected chips are filled with dark gold and unselected chips get an `outline` border, so the two states
  are easy to tell apart.
- The logo appears on the login screen (`assets/images/logo.jpg`) and as the app icon on Android
  and the web (the guitar pick cut out of the logo, on black). The app's name is now "Educação Musical".

## Consequences

- The app looks like the school's brand, and dark screens use less battery on OLED phones.
- No light mode for now. Adding one later means a second `ColorScheme` in the same file.
- The logo images come from a photo of a 3D mockup, not from the original artwork. If the school has
  a vector or transparent PNG version of the logo, the login image and icons should be regenerated from it.
  Files to replace: `assets/images/logo.jpg`, `android/app/src/main/res/mipmap-*/ic_launcher.png`,
  `web/favicon.png`, `web/icons/*.png` (including `apple-touch-icon.png`); the background `#0A0A0A` is also in `web/index.html` and `web/manifest.json`.

Update (ADR 0046): the app is now called Notare and is not the school's. The palette stays as it is, now as the product's; the first school's logo is no longer in the app.

Update (ADR 0059): the app is called Educação Musical again; the palette is unchanged.
