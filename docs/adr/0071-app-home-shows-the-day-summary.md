# 0071. The app's home shows the day summary

- Status: Accepted
- Date: 2026-12-31

## Context

The app's home only had the menu, plus *Aulas de hoje* for teachers ([ADR 0070](0070-app-calendar-replaces-agenda-and-lessons-screens.md) kept it). The site already opens on the day summary from `GET /home` ([ADR 0055](0055-lessons-in-the-api.md)): what needs attention today, without opening each menu. The owner approved the same screen for the app, in the dark gold theme, on 2026-12-31.

## Decision

- The home loads `GET /home` (`lib/api/home_api.dart`, `HomeSummary` in `lib/domain/home.dart`) and draws it in `HomeSummaryView` (`lib/screens/home_summary.dart`).
- The owner sees an alert with the late invoices and the ones due today, four numbers (late, due today, payouts to pay, lessons today), *Precisa de atenção* and *Hoje* (lessons and trial classes). A teacher sees only the lessons of the day and trial classes, with no money.
- The trial class line only shows when there is one, and tapping it opens the interested list.
- Tapping a lesson opens *Registro da aula* with the permissions in `Access`; the other taps open invoices, payouts and the calendar. The summary loads again when the person comes back.
- The menu buttons move under *Atalhos*, below the summary.
- The teacher's *Aulas de hoje* list (`TodayLessons`, `LessonList`) is removed, which replaces the last point of ADR 0070. The holiday notice that list showed is not on the home any more: `GET /home` does not return holidays.

## Consequences

- All sums stay in the API; the app only shows them ([ADR 0033](0033-own-api-with-supabase-for-database-and-login.md)).
- One more request when the home opens, which also generates the day's missing lessons, as `GET /lessons` does.
