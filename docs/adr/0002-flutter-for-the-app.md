# 0002. Flutter for the app

- Status: Accepted
- Date: 2026-12-06

## Context

The school needs an Android app for the owner and teachers. Later, students and parents
(some with iPhones) will use it too, and the owner would like to use it on a computer.
The developer has no Android experience.

Options considered: Flutter, Kotlin with Jetpack Compose, React Native.

## Decision

Use Flutter (Dart), targeting Android first, with web and iOS from the same code.

## Consequences

- One codebase for Android, iPhone and web; the web build is also the fastest way to test screens.
- Hot reload makes learning faster.
- Development uses VS Code with the Flutter extension and the Android command-line tools,
  without Android Studio; testing is on a real phone over USB or on Chrome.
- Kotlin/Compose (the official Android path) is Android-only and has a steeper start; not chosen.
