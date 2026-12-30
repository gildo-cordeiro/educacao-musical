# 0057. The agenda is a calendar and replaces the Horários screen

- Status: Accepted
- Date: 2026-12-30

## Context

The site had two screens for the same week: *Aulas e agenda* (a list of lessons per day) and *Horários* (a table of weekly slots). The owner asked for a calendar like Google Agenda and noticed that, with it, *Horários* would not need a menu entry.

Two kinds of entries look alike in a calendar but change different things: a lesson of a weekly slot (editing the slot changes every week from today on) and a single day (cancelling or making up one lesson changes only that day).

## Decision

- *Aulas e agenda* shows Dia, Semana and Mês as a calendar (time grid for day and week, month grid with up to three chips per day) and keeps Lista, the old day list with the *Registrar* buttons. On narrow screens Dia keeps the time grid (one column), Semana shows a list per day and Mês a mini-calendar with the day's list, because a seven-column grid does not fit.
- Every entry is a lesson (solid gold, with the repeat icon when it comes from a weekly slot), a make-up lesson (lighter gold, only that day), a free slot (dashed), a cancelled lesson (grey) or a deactivated slot (striped, owner only). Clicking one opens a card (popover on desktop, a dialog at the bottom of the screen on mobile).
- The card keeps the two scopes apart: *Cancelar só esta aula* and the make-up apply to the day; *Editar horário fixo* opens the slot form and says that the change holds every week from today on, that future lessons nobody touched are rebuilt, and that registered or cancelled ones stay.
- The owner creates, edits, deactivates and deletes slots in the same screen (*Novo horário*, or a click on an empty cell of the grid, which fills in the day and time). The slot form follows the API: with students the teacher cannot change, the slot cannot be deactivated or deleted and the spots cannot go below the enrolled students.
- A group slot that still has spots offers *Matricular aluno aqui* on its lesson card too; a slot with no student at all shows as a free slot.
- *Horários* leaves the menu and `/horarios` redirects to `/aulas`. A free slot offers *Matricular aluno aqui*, which opens the new-enrollment form with that slot and teacher chosen (`/matriculas?novo=<slot>&professor=<teacher>`).
- `GET /lessons` takes at most 31 days, so a month or a week across two months is read in chunks of up to 31 days. The API gives no slot id on a lesson, so the site matches a lesson to its slot by weekday, teacher and start time.

## Consequences

- One place shows the week, the free spots and the lessons, and the menu has one entry less.
- Moving a single lesson to another time is not possible: the API only cancels the day or makes up an absence. It is tracked in issue #174.
- The match by weekday, teacher and start time can fail if two slots of one teacher start at the same time on the same weekday; the API forbids that conflict for the teacher, so it does not happen today.
