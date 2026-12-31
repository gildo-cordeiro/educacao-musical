# 0046. A neutral product brand (Notare) and the school's own logo

- Status: Superseded in part by [ADR 0059](0059-educacao-musical-android-brand.md) (name, login, icons and id)
- Date: 2026-12-13

## Context

Issue #81. The app was the first school's: its name "Educação Musical", its logo on the login screen, its
`applicationId` (`br.com.escolamusica.escola_musica`). The app that goes to the stores belongs to every school, and an
application id can't change after the first publication.

## Decision

- **Name: Notare.** Gildo chose it. The INPI search (13/12/2026, all classes) found no mark "Notare" in classes 9, 41
  or 42, only one in class 5 (pharmaceuticals). "Escalla" was dropped because a mark in force exists in class 41
  (education), and "Tempora" and "Arpejo" for pending or granted marks in classes 41 and 42. This is a search, not legal
  advice: filing the mark is Gildo's call.
- **Id: `br.app.notare`** on Android (`applicationId`, `namespace`, the `MainActivity` package) and iOS (bundle id), the
  reverse of `notare.app.br`, a domain Gildo registers himself so the id is really his (`notare.com.br` already has an
  owner). The old id was never published, but installing the new one needs the old app uninstalled: it's a different app
  to Android. The Dart package name (`escola_musica`) and the API's Kotlin package (`br.com.escolamusica.api`) are internal
  and stay.
- **Login shows the product, the app shows the school.** The login screen shows the "Notare" wordmark and
  "Gestão para escolas de música" instead of the school's image; the title, web manifest, `index.html`, Android label,
  iOS display name and the push notification's default title say Notare. After the login, the home header shows the
  school's name (already there) and its logo.
- **Provisional icons.** The launcher, web and iOS icons are a gold "N" in Outfit on the theme's black, generated for now;
  the Android splash is already plain black and iOS's launch image is black with the same mark. They are placeholders until
  Gildo has real art. The palette (ADRs 0012 and 0016) doesn't change.
- **The logo lives in the database.** `schools.logo` (`bytea`) and `logo_content_type` (migration 0029), served by
  `GET /school/logo` and written by `PUT`/`DELETE` (administrator only, `ServiceDatabase.run`, like the rest of the
  school's settings). The service accepts PNG, JPEG or WebP, checks the file's first bytes against the declared type,
  and refuses more than 256 KB; the app asks the picker for at most 512 px, so a normal logo is far below that. No file
  storage service is needed, which keeps the free plans (Supabase and Cloud Run) as they are, and RLS still applies to
  reads. If logos ever grow, they can move to object storage with the same endpoints.

## Consequences

- Teachers see the logo too (the read is open to every role in the school); only the administrator changes it.
- The logo is fetched on each home load (`Cache-Control: no-store`), one small request. A failure there never blocks the
  home screen.
- A school without a logo shows no image in the header and a placeholder in its settings.
- The first school keeps working untouched, but its testers must uninstall the old app and install the new one.
