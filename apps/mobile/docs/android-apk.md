# Android APK from GitHub Actions

GitHub Actions builds the Android app, so no computer needs to run Gradle.
The workflow is [.github/workflows/android-apk.yml](../../../.github/workflows/android-apk.yml)
and the decision is in [ADR 0014](../../../docs/adr/0014-apk-built-by-github-actions.md).

## How it works

The workflow runs only when started by hand, to save GitHub Actions minutes:
**Actions > Android APK > Run workflow**, pick the branch under **Use workflow from**, **Run workflow**. Each run:

1. `flutter build apk --release`, signed with the school's key if its secrets exist
   ([below](#one-time-setup-the-signing-key)), with the Supabase URL, the publishable key and the API's address written to `apps/mobile/config.json` and passed with
   `--dart-define-from-file`, as when running locally.
2. The APK is saved as an **artifact** of the run for 14 days, named after the branch and commit
   (e.g. `escola-musica-main-1a2b3c4.apk`).
3. On `main` only: the APK replaces the one in the GitHub release named **latest**,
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

## Lint of the release build

`apps/mobile/android/build.gradle.kts` turns off the `lintVital*` tasks of every module. They are the release build's
Android lint check, and with the current Android Gradle Plugin it crashes (`NoSuchMethodError` in `JavaDocParser`)
while reading `ExifDataCopier.java` of the `image_picker_android` plugin, which failed every APK build. The app's code
is still checked by `flutter analyze` and the tests on every pull request. If a later plugin or AGP update fixes the crash, remove the block and try a build.

## Downloading the APK on the phone

The repository is public, so the release can be downloaded without logging in to GitHub.

- **Latest `main`** (the usual case): open the repository > **Releases** > **Última versão (main)** >
  tap `escola-musica.apk`. Bookmark it: the link is always
  `https://github.com/gildo-cordeiro/educacao-musical/releases/download/latest/escola-musica.apk`.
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

The first APK with the Educação Musical id (`br.com.educacaomusical`) installs next to the old Notare app, not over it. Uninstall the Notare app first ([ADR 0059](../../../docs/adr/0059-educacao-musical-android-brand.md)).

Once the signing key below is set up, every APK is signed with the same key, so a new APK installs
over the old one and keeps the login: open it and tap **Update** (Atualizar).

Without the key (before the setup, or if the secrets are deleted) each APK is signed with a different temporary key
and Android refuses to install it over the old one ("App not installed" / "conflicts with an existing package").
Then uninstall the app first (press and hold the icon > **Uninstall**) and install the new APK.
Data is in Supabase, so only the login is lost. The same happens once when switching from a temporary key
to the real one.

An APK from before the role picker (ADR 0042) doesn't send the active role: a login with two roles (an administrator who
also teaches) sees an empty app on it until a newer APK is installed.

## One-time setup: the signing key

Android only installs an update if it is signed with the same key as the installed app
([ADR 0027](../../../docs/adr/0027-release-apk-signed-with-a-kept-key.md)). The key is a file (a *keystore*) plus a password.
It lives in two places: in GitHub secrets, where the workflow uses it, and in a backup that you keep.
It is never committed (`*.jks` is in `.gitignore`).

If the key is lost, the next APK can't update the installed app: everyone has to uninstall and install again,
once. Nothing in the database is lost.

### 1. Create the key on your laptop

This uses `keytool`, which comes with Java. It doesn't run Gradle or anything heavy.

Run these in your home folder (`cd ~`), not inside the repository.

1. Check if it is installed: `keytool -help`. If the command is not found, install Java:
   `sudo apt install openjdk-17-jre-headless`.
2. Create the key (it asks for a password twice: pick a long one and save it in your password manager):

   ```
   keytool -genkeypair -keystore escola-musica-release.jks -storetype PKCS12 \
     -alias escola-musica -keyalg RSA -keysize 2048 -validity 10000 \
     -dname "CN=Educacao Musical, O=Educacao Musical, C=BR"
   ```

   The alias must be `escola-musica`: the workflow looks for that name.
3. Turn the file into text, to paste on GitHub:

   ```
   base64 -w0 escola-musica-release.jks > keystore-base64.txt
   ```

### 2. Create the two secrets on GitHub

Repository > **Settings > Secrets and variables > Actions > New repository secret**:

| Name | Value |
|------|-------|
| `ANDROID_KEYSTORE_BASE64` | The whole content of `keystore-base64.txt` (one long line). |
| `ANDROID_KEYSTORE_PASSWORD` | The password you typed in step 1. |

Then delete `keystore-base64.txt`: `rm keystore-base64.txt`.

### 3. Back up the key

Keep `escola-musica-release.jks` and its password somewhere safe outside the laptop, for example
the file in your Google Drive and the password in your password manager (not in the same place).
Never put them in the repository or in a chat.

### 4. Check

After this change is merged, start a run on `main` (**Actions > Android APK > Run workflow**). The run's summary page says
**Signed with the release key.** Without the secrets it shows a warning and says **Signed with a temporary debug key**;
if the secrets don't match (wrong password, or text cut when pasting) the run fails at **Write the signing keystore**.

Install this APK once after uninstalling the old one (see [Updating](#updating)); from then on, updates install on top.
