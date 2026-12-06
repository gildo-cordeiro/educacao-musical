# 0014. The Android APK is built by GitHub Actions

- Status: Proposed
- Date: 2026-12-06

## Context

Building the Android app needs Gradle, which is too heavy for the developer's laptop.
The owner and teachers install the app from an APK, not the Play Store, at least for now.
Issues #20 (analysis and tests on every push) and #22 (release build and installation) ask for this.

## Decision

- A GitHub Actions workflow runs `flutter analyze`, `flutter test` and `flutter build apk --release`
  on every push to any branch, and keeps the APK as a run artifact for 14 days.
- Runs on `main` also replace the APK in a GitHub release named `latest`, with a fixed file name,
  so the phone can always download from the same link.
- The Supabase URL is committed in the workflow. This narrows ADR 0006 for CI builds only: the URL is not
  secret and the project ref is already committed for migrations (ADR 0013). The publishable key stays
  out of the repo as a GitHub secret (ADR 0006).
- Until #22, the release build is signed with the build machine's debug key.

How to set it up and install: [docs/android-apk.md](../android-apk.md).

## Consequences

- Nothing is compiled locally; testing on a phone is download and install.
- Each run uses GitHub Actions minutes (a few minutes per push).
- The debug key changes on every run, so a new APK only installs after uninstalling the old one.
  A fixed release keystore, kept as a GitHub secret, fixes this in #22.
- The release is visible only to people with access to the private repository.
