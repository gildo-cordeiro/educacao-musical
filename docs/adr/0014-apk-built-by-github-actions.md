# 0014. The Android APK is built by GitHub Actions

- Status: Proposed; the debug-key signing is superseded by ADR 0027, and checks on pull requests are in ADR 0025
- Date: 2026-12-06

## Context

Building the Android app needs Gradle, which is too heavy for the developer's laptop.
The owner and teachers install the app from an APK, not the Play Store, at least for now.
Issues #20 (analysis and tests in CI) and #22 (release build and installation) ask for this.
The repository is private, so every run spends GitHub Actions minutes from a limited free quota.

## Decision

- A GitHub Actions workflow runs `flutter analyze`, `flutter test` and `flutter build apk --release`
  and keeps the APK as a run artifact for 14 days.
- It runs only when started by hand (**Run workflow**, on any branch), not on every push, to save minutes.
- Runs on `main` also replace the APK in a GitHub release named `latest`, with a fixed file name,
  so the phone can always download from the same link.
- The Supabase URL is committed in the workflow. This narrows ADR 0006 for CI builds only: the URL is not
  secret and the project ref is already committed for migrations (ADR 0013). The publishable key stays
  out of the repo as a GitHub secret (ADR 0006).
- Until #22, the release build is signed with the build machine's debug key.

How to set it up and install: [apps/mobile/docs/android-apk.md](../../apps/mobile/docs/android-apk.md).

## Consequences

- Nothing is compiled locally; testing on a phone is download and install.
- Minutes are spent only when someone wants an APK.
- Analysis and tests don't run by themselves either: a push that breaks them is only caught
  at the next manual run, or by running them locally. Running them on every push (part of #20)
  can be added later as a lighter, separate trigger.
- After a merge into `main`, the `latest` release changes only once a run is started on `main`.
- The debug key changes on every run, so a new APK only installs after uninstalling the old one.
  A fixed release keystore, kept as a GitHub secret, fixes this in #22.
- The release is visible only to people with access to the private repository.
