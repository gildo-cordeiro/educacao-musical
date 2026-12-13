# 0027. The release APK is signed with a key kept in GitHub secrets

- Status: Proposed
- Date: 2026-12-07

## Context

Until now the release APK was signed with the build machine's debug key, which changes every run (ADR 0014),
so each update meant uninstalling the app and logging in again. Android installs an update only if it is signed
with the same key. Issue #22 asks for a signed release APK with the keystore kept out of the repository.
The developer's laptop can't run Gradle or Android Studio.

## Decision

- The keystore is created once with `keytool` (it comes with Java; no Gradle), alias `escola-musica`, PKCS12.
- It is stored as two GitHub secrets: `ANDROID_KEYSTORE_BASE64` (the file as base64) and `ANDROID_KEYSTORE_PASSWORD`.
  A copy of the file and the password are kept by the developer outside the repository.
- The APK workflow decodes the keystore to the runner's temporary folder, checks that it opens, and passes its path
  and password to Gradle as environment variables. `android/app/build.gradle.kts` uses it when the path is set and falls
  back to the debug key otherwise (local builds, or before the secrets exist), with a warning in the run.
- Not the Play Store for now: the APK is still installed from the GitHub release.

## Consequences

- Updates install over the installed app and keep the login.
- Losing the key (or its password) means everyone uninstalls and installs once more; the data is in Supabase.
- If the Play Store is used later, this key can be the upload key for Play App Signing.

Setup: [apps/mobile/docs/android-apk.md](../../apps/mobile/docs/android-apk.md#one-time-setup-the-signing-key).
