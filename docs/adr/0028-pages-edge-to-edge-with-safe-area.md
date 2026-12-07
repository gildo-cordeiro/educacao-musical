# 0028. Edge to edge with transparent system bars; pages in a SafeArea

- Status: Accepted
- Date: 2026-12-07

## Context

Android 15 and later draw apps edge to edge, so app bars and bottom buttons ended up under the
status bar and the phone's navigation bar. Older Android versions don't do this by default, so the
layout changed from one phone to another.

## Decision

- `main()` turns on `SystemUiMode.edgeToEdge` on every version and sets `appSystemUiStyle`
  (`lib/theme.dart`): transparent bars with light icons.
- `GlowTransitionsBuilder` wraps every page as `GlowBackground(child: SafeArea(child: page))`, so the
  glow (ADR 0016) fills the screen behind the bars while the content stays clear of them.
- Screens don't add their own `SafeArea`. Bottom sheets aren't pages, so each one wraps its content
  in `SafeArea`.

## Consequences

- The same layout on every Android version, and no button under the navigation bar.
- Lists stop above the navigation bar instead of scrolling behind it.
- `test/theme_test.dart` checks that the glow fills the screen and that the app bar and buttons stay
  inside the system bar padding.
