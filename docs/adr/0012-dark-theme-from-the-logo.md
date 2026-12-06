# 0012. Dark theme based on the school's logo

- Status: Accepted
- Date: 2026-12-06

## Context

The school is called "Educação Musical" and its logo is gold on black, with white and silver text.
The app used Flutter's default purple theme, which had nothing to do with the school.

## Decision

- One central `ThemeData` in `lib/theme.dart`, dark only: black background, gold as the main color
  (buttons, focus, highlights), white and silver for text. Brand colors live in `BrandColors`.
- Screens take colors from `Theme.of(context).colorScheme`, never hard-coded colors.
- Every text/background pair in the color scheme must reach WCAG AA contrast (4.5:1), and outlines 3:1.
  `test/theme_test.dart` checks this, so a color change that breaks contrast fails the tests.
- The logo appears on the login screen (`assets/images/logo.jpg`) and as the app icon on Android
  and the web (the guitar pick cut out of the logo, on black). The app's name is now "Educação Musical".

## Consequences

- The app looks like the school's brand, and dark screens use less battery on OLED phones.
- No light mode for now. Adding one later means a second `ColorScheme` in the same file.
- The logo images come from a photo of a 3D mockup, not from the original artwork. If the school has
  a vector or transparent PNG version of the logo, the login image and icons should be regenerated from it.
