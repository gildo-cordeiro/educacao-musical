# Notifications (daily money summary)

Every morning at 8:00 (Brasília), each school's administrators (and teachers, with their own lessons) get a notification on the phone with what needs attention in their school, for example:

> **Resumo do dia**
> Vencem hoje: 2 mensalidades (R$ 300,00)
> Atrasadas: 1 (R$ 150,00)
> Repasses a pagar: 3 (R$ 225,00)

The same message also lists the day's lessons and trial classes (`Aulas hoje: 11`, `Aula experimental: Paulo às 15:00`). Teachers who are not administrators get their own message, **Suas aulas de hoje**, with only their lessons and trial classes ([ADR 0055](adr/0055-lessons-in-the-api.md)).

Days with nothing due, overdue, to pay or to teach send nothing. The day is marked once per school, as soon as anyone there gets a message. The administrator's message names no one; a teacher's message names the trial class's person, since it is their own. It works in the web app opened from the iPhone's home screen
icon (iOS 16.4 or newer; [apps/mobile/docs/web-app.md](../apps/mobile/docs/web-app.md)), and in Chrome on a computer or Android. The Android APK has no
notifications yet (issue #32). The decision is in [ADR 0030](adr/0030-web-push-daily-summary.md).

## How it works

1. On an administrator's home screen, the card **Avisos de mensalidades e repasses** > **Ativar avisos** asks the phone for
   permission and saves this phone in the database (`push_subscriptions`). In a Safari tab, the card explains how to add the
   app to the home screen instead, because iPhones only allow notifications there.
2. The workflow [.github/workflows/daily-summary.yml](../.github/workflows/daily-summary.yml) runs every day at 08:00
   (GitHub may start it a few minutes late) and calls the API's `POST /jobs/daily-summary` with the secret `API_JOBS_TOKEN`
   ([ADR 0049](adr/0049-invites-and-daily-summary-in-the-api.md)).
3. The API (`apps/api/.../notifications/`) creates the month's missing invoices, works out each school's summary and sends it
   to each saved phone of that school's active administrators. Phones that no longer accept notifications (the app was removed from the home screen,
for example) are taken off the list.

Signing out removes this phone from the list, so the next person who logs in on it doesn't get the administrator's summary.

## Setup

Once, by Gildo: the API's two secrets and the GitHub secret `API_JOBS_TOKEN`
([apps/api/docs/deploy.md](../apps/api/docs/deploy.md), step 8). The keys that sign the notifications are created by the
API the first time someone taps **Ativar avisos** and kept in `push_keys` (the same ones the Edge Function made, so phones already
subscribed keep working).

## Trying it

1. After the merge, wait for **Supabase migrations**, **Supabase Edge Functions** and **Web app** to finish in **Actions**.
2. On the iPhone, open the app from the home screen icon, log in as the owner and tap **Ativar avisos**, then **Permitir**.
3. On GitHub: **Actions > Daily summary > Run workflow**. Open the run: at the bottom of its **Summary** page,
   `{"sent":1,...}` means a notification went out.
   `"sent":0` means one of: today's summary already went out (by the 08:00 run or an earlier test; try again tomorrow),
   nothing is due, overdue or to pay today, or no administrator phone is saved yet (step 2).

The summary goes out at most once a day per school, and the day counts as done as soon as the summary is handed to the function.
If sending fails that morning, it isn't retried; the next one comes the following day.

## If something fails

- **Daily summary** fails with "Missing the API_JOBS_TOKEN secret": add it (deploy.md, step 8). With 403 the value differs from
  the API's `api-jobs-token`; with 503 the API has no token yet (run **API deploy** after creating the secret).
- The card shows **Avisos bloqueados**: on the iPhone, **Ajustes > Notificações > Educação Musical** > allow.
- "Não foi possível concluir" when tapping **Ativar avisos**: open **Cloud Run > music-school-api > Logs**
  and copy the latest error into the chat.
- "Este navegador não deixou ativar os avisos" or another error that isn't in the function's Logs: the problem was on the
  phone. Close the app (swipe it away), open it again from the icon and retry; if it repeats, send the message in the chat.
- A phone saved before this change keeps working: the notification is encrypted the same way, only the sender changed.
- If the summary stops arriving, check **Actions > Daily summary**: each morning should have a green run.
