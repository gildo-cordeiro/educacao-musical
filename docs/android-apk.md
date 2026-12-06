# Android APK from GitHub Actions

GitHub Actions builds the Android app, so no computer needs to run Gradle.
The workflow is [.github/workflows/android-apk.yml](../.github/workflows/android-apk.yml)
and the decision is in [ADR 0014](adr/0014-apk-built-by-github-actions.md).

## How it works

The workflow runs only when started by hand, to save GitHub Actions minutes:
**Actions > Android APK > Run workflow**, pick the branch under **Use workflow from**, **Run workflow**. Each run:

1. `flutter analyze` and `flutter test`. If either fails, no APK is built.
2. `flutter build apk --release`, with the Supabase URL and the publishable key written to `config.json` and passed with
   `--dart-define-from-file`, as when running locally.
3. The APK is saved as an **artifact** of the run for 14 days, named after the branch and commit
   (e.g. `escola-musica-main-1a2b3c4.apk`).
4. On `main` only: the APK replaces the one in the GitHub release named **latest**,
   always with the same file name, `escola-musica.apk`.

A run takes about 5 to 10 minutes and uses the repository's GitHub Actions minutes.

## One-time setup: the publishable key secret

The Supabase URL is in the workflow (it is not secret). The publishable key is kept as a GitHub secret
so that it is not committed (ADR 0006). Create it yourself on GitHub; never paste it in a chat or a file.

1. In Supabase: **Project Settings > API Keys**, copy the **Publishable key** (starts with `sb_publishable_`).
   Never use the **Secret key**.
2. On GitHub, open the repository > **Settings > Secrets and variables > Actions > New repository secret**.
3. Name `SUPABASE_PUBLISHABLE_KEY`, paste the key, **Add secret**.
4. Start a run on `main`: **Actions > Android APK > Run workflow** (this button appears once the workflow
   is on `main`). When it is green, the APK is in the release.

After merging something into `main`, start a run on `main` to update the release: it is not automatic.

Without the secret, the run fails at the **Write config.json** step with a message pointing here.

## Downloading the APK on the phone

The repository is private, so the phone's browser must be logged in to GitHub (or use the GitHub app).

- **Latest `main`** (the usual case): open the repository > **Releases** > **Última versão (main)** >
  tap `escola-musica.apk`. Bookmark it: the link is always
  `https://github.com/gildo-cordeiro/music-school-app/releases/download/latest/escola-musica.apk`.
- **A branch under review**: start a run on that branch, then open it in **Actions** >
  **Artifacts** at the bottom > download. It comes as a `.zip`; open it in **My Files** (Meus arquivos)
  and extract it to get the `.apk`.

## Installing on a Samsung phone

The first time, Android asks to allow installing apps from outside the Play Store:

1. Open the downloaded `.apk` (from the download notification, or **My Files > Downloads**).
2. Android warns that the browser (Chrome, Samsung Internet or My Files) can't install unknown apps.
   Tap **Settings** and turn on **Allow from this source** (Permitir desta fonte). Go back.
3. Tap **Install**. If Play Protect warns about an unknown app, tap **More details > Install anyway**.
4. The app shows up as **Educação Musical**.

To turn the permission off again: **Settings > Apps > (the browser) > Install unknown apps**.

### Updating

For now every build is signed with a different temporary key (the build machine's debug key),
so Android refuses to install a new APK over the old one ("App not installed" / "conflicts with an existing package").
Uninstall the app first (press and hold the icon > **Uninstall**), then install the new APK.
Data is in Supabase, so only the login is lost. A fixed signing key comes with issue #22.
