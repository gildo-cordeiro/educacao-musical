# Notifications (daily money summary)

Every morning at 8:00 (Brasília), each school's administrators get a notification on the phone with what needs attention in their school, for example:

> **Resumo do dia**
> Vencem hoje: 2 mensalidades (R$ 300,00)
> Atrasadas: 1 (R$ 150,00)
> Repasses a pagar: 3 (R$ 225,00)

Days with nothing due, overdue or to pay send nothing. It works in the web app opened from the iPhone's home screen
icon (iOS 16.4 or newer; [apps/mobile/docs/web-app.md](../apps/mobile/docs/web-app.md)), and in Chrome on a computer or Android. The Android APK has no
notifications yet (issue #32). The decision is in [ADR 0030](adr/0030-web-push-daily-summary.md).

## How it works

1. On an administrator's home screen, the card **Avisos de mensalidades e repasses** > **Ativar avisos** asks the phone for
   permission and saves this phone in the database (`push_subscriptions`). In a Safari tab, the card explains how to add the
   app to the home screen instead, because iPhones only allow notifications there.
2. The workflow [.github/workflows/daily-summary.yml](../.github/workflows/daily-summary.yml) runs every day at 08:00
   (GitHub may start it a few minutes late) and calls the Edge Function `push-notifications`.
3. The function asks the database what to say (`daily_notifications()`, migration 0024) and sends each school's summary
   to each saved phone of that school's active administrators. Phones that no longer accept notifications (the app was removed from the home screen,
for example) are taken off the list.

Signing out removes this phone from the list, so the next person who logs in on it doesn't get the administrator's summary.

## Setup

None beyond merging: the migration and the function are applied by their workflows, and the daily workflow reuses the
`SUPABASE_ACCESS_TOKEN` secret ([migrations.md](migrations.md)). The keys that sign the notifications are created by the
function the first time someone taps **Ativar avisos**.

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

- **Daily summary** fails with "Could not read the secret key": the `SUPABASE_ACCESS_TOKEN` can't read API keys.
  Generate a new token at https://supabase.com/dashboard/account/tokens and replace the secret's value on GitHub.
- The card shows **Avisos bloqueados**: on the iPhone, **Ajustes > Notificações > Educação Musical** > allow.
- "Não foi possível concluir" when tapping **Ativar avisos**: open Supabase > **Edge Functions > push-notifications > Logs**
  and copy the latest error into the chat.
- "Este navegador não deixou ativar os avisos" or another error that isn't in the function's Logs: the problem was on the
  phone. Close the app (swipe it away), open it again from the icon and retry; if it repeats, send the message in the chat.
- If the summary stops arriving, check **Actions > Daily summary**: each morning should have a green run.
