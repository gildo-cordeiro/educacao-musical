# How to run

## 1. Supabase

1. Create an account at https://supabase.com and click **New project**.
   - Name: `music-school` · Region: **South America (São Paulo)** · save the database password.
2. Create the database tables. On the project's own Supabase this is automatic: GitHub Actions applies
   every file in `supabase/migrations/` (one-time setup in [migrations.md](../../../docs/migrations.md)).
   Wait until the run is green in the repository's **Actions** tab before step 3.
   On another Supabase project (for example a personal test one), open **SQL Editor > New query**
   and run each file in `supabase/migrations/` in number order, starting with `0001_initial_schema.sql`.
3. Go to **Authentication > Users > Add user > Create new user** and create the owner's login first.
   The first login ever created becomes the owner; later ones become teachers.
   On the school's project, migration 0020 needs the school owner's phone login to exist first ([production.md](../../../docs/production.md#before-the-school-starts-using-it)).
4. Copy the keys:
   - **Project Settings > Data API**: Project URL.
   - **Project Settings > API Keys**: Publishable key (starts with `sb_publishable_`).
   - Never put the **Secret key** in the app.

## 2. App configuration

The app is in `apps/mobile/`; run the `flutter` commands on this page from there.

```
cd apps/mobile
cp config.example.json config.json
```

If your copy of the repository is from before the app moved to `apps/mobile/` (ADR 0038), move your old `config.json`
from the root into `apps/mobile/`, and delete the leftover root folders that git no longer tracks: `build/`, `.dart_tool/`,
`android/`, `ios/` and `api/`.

Edit `config.json` with the URL and publishable key. This file is in `.gitignore` and never goes to GitHub.
`API_URL` is the address of our API: the example already has the published one on Cloud Run ([apps/api/docs/deploy.md](../../api/docs/deploy.md)).
To use an API running on your own computer instead ([apps/api/README.md](../../api/README.md#running-it-against-supabase)),
set it to `http://localhost:8080` (Chrome only: on a phone `localhost` is the phone itself, so keep the published address there).

## 3. Run

Install dependencies once (and after `pubspec.yaml` changes):

```
flutter pub get
```

**On Chrome** (fastest for checking screens):

```
flutter run -d chrome --dart-define-from-file=config.json
```

**On an Android phone without building locally**: install the APK that GitHub Actions builds when you start it
([android-apk.md](android-apk.md)).

**On an Android phone over USB** (closest to real use; lighter than an emulator):

1. On the phone: Settings > About phone > tap **Build number** 7 times to enable developer mode.
2. Settings > Developer options > turn on **USB debugging**.
3. Plug in the cable and accept "Allow USB debugging?".
4. `flutter devices` should list the phone. Then:

```
flutter run --dart-define-from-file=config.json
```

While the app is running, press `r` in the terminal to reload after a code change (hot reload),
`R` to restart, `q` to quit.

## 4. Giving a teacher a login

In the app, logged in as the owner: **Professores** > tap the teacher (or **Novo professor**) >
fill **Celular / WhatsApp** > save. The app gives you an invite code to send by WhatsApp; the teacher taps **Recebi um convite** on the login screen,
types the phone and the code, and creates a password. This needs a one-time setup in Supabase: [edge-functions.md](../../../docs/edge-functions.md#one-time-setup).

## 5. Tests

In `apps/mobile/`:

```
flutter test
```

Database tests need a local PostgreSQL (`sudo apt install postgresql`); each test file gets its own throwaway database, created and dropped by the script. From the repository root:

```
PGHOST=localhost PGUSER=postgres supabase/tests/run.sh
```

API tests need Java 21 and Docker; they build their own PostgreSQL from `supabase/migrations/`. From the repository root:

```
cd apps/api && ./gradlew build
```

Running the API against Supabase: [apps/api/README.md](../../api/README.md#running-it-against-supabase).

## Common problems

| Problem | Fix |
|---------|-----|
| `Unable to locate Android SDK` | Accept licenses with `sdkmanager --licenses`, then install packages; open a new terminal. |
| Phone not listed in `flutter devices` | Check USB debugging, accept the prompt on the phone, try another cable (some only charge). |
| Login says "Login ou senha incorretos" | Check the user exists in Supabase and its e-mail is confirmed. Owner logins (e-mail or `<digits>@tel.invalid`): "Auto Confirm User" when creating. Teachers log in with their phone; they must first use the invite code (**Recebi um convite**) and create a password ([edge-functions.md](../../../docs/edge-functions.md)). |
| "Não encontramos esse cadastro." on the home screen | The home screen reads the profile from the API (`GET /profile`) and the login has no profile: the SQL script was not run, or the user was created before running it; delete and recreate the user. |
| "Sem conexão" or "O servidor está com problema" on the home screen | Check that `API_URL` in `config.json` is right and that `<API_URL>/actuator/health` answers `{"status":"UP"}`. In Chrome, a site or local port the API's CORS doesn't allow also shows "Sem conexão" ([apps/api/README.md](../../api/README.md), `CORS_ALLOWED_ORIGINS`). |
| "Seu login não tem um perfil ativo na escola." on the home screen | The login has no active row in `user_roles`: its roles ended, or it was created while more than one school exists, so the login trigger joined it to none (ADR 0041, ADR 0042). |
| "Perfil desconhecido. Saia e entre de novo no app." | The app sent an unknown `X-Role`; sign out and in again. |
| Forgot the password | **Esqueci a senha** with the e-mail or phone of the login: the link goes to the person's e-mail ([ADR 0072](../../../docs/adr/0072-password-recovery-by-e-mail-link.md)). With no e-mail: an administrator opens the teacher and taps **Gerar código para nova senha**; then **Recebi um convite** ([edge-functions.md](../../../docs/edge-functions.md)). |
| "Não foi possível carregar seu perfil" | `API_URL` is missing from `config.json` or isn't a valid address. |
| Phone says "App not installed" when updating | Uninstall the old app first; each APK is signed with a different temporary key ([android-apk.md](android-apk.md#updating)). |
| Blank app / connection error | `config.json` missing or wrong (it needs `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` and `API_URL`); you must pass `--dart-define-from-file=config.json`. |
