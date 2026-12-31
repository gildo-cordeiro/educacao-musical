# 0073. Readjusting enrollment fees when a plan price changes

- Status: Accepted
- Date: 2026-12-31

## Context

Each enrollment keeps its own `monthly_fee`, copied from the plan only when the enrollment is created, and each invoice keeps the amount it was generated with (three months ahead). Changing a plan's price therefore changed nothing for the students already enrolled. On 2026-12-31 the administrator raised Start to R$ 70 and Comfort to R$ 140 and January's invoices stayed at R$ 60 and R$ 120. The enrollment form made it worse: on an existing enrollment the fee was locked as typed by hand, and choosing the plan that was already chosen fires no change event, so nothing offered today's price.

The database already keeps open invoices in step with the enrollment: `sync_open_invoices` (trigger on `enrollments`) rewrites the amount and due date of every open invoice from the current month on whenever `monthly_fee` changes, with no way to start later.

There is no price history, so the API can't tell a fee that is simply the plan's old price from one agreed separately with a family.

## Decision

- **The owner chooses, the API applies.** `GET /enrollments/fee-differences` lists the active enrollments whose fee differs from the plan's current price (by the instrument's price tier). `POST /enrollments/fee-readjustment/preview` and `POST /enrollments/fee-readjustment` take a start month and enrollment ids and answer the same summary: enrollments, open invoices to update, paid invoices kept, and the monthly total before and after. Only the administrator can call them.
- **The start month is the current or the next month.** Open invoices from that month on get the new fee; paid invoices and every invoice of an earlier month are never changed. The trigger also drops open invoices before the enrollment's first billing month, so the API puts back every open invoice before the start month (re-creating the ones the trigger dropped) after it has run, and then sets the amount of the open ones from the start month on itself, so the result does not depend on the database clock being in the same month as the API's.
- **The list can go stale.** Every id sent must still be in the differences list; otherwise the answer is 422 "A lista mudou. Abra o reajuste de novo." and nothing is changed.
- **Fees agreed separately are the owner's call.** The screens group the differences by plan, current fee and new fee and start with the largest group of each plan price chosen; other groups come unchecked with "Parece um valor combinado à parte". The heuristic only sets the starting checkboxes; the API changes exactly what it is sent.
- **Where it shows.** The site and the app show a notice on the **Planos** tab with the number of enrollments that differ and a **Reajustar mensalidades** button, and open the same screen right after a plan is saved with a new price. On an existing enrollment, a notice under **Mensalidade** says what the plan costs today and offers **Usar R$ X**. Changing the plan or instrument of an enrollment makes the fee follow the plan again.

## Consequences

- A price rise reaches the students already enrolled from one screen, with a summary of what changes before anything is saved, and without touching what was already paid or is already past.
- Lowering a price works the same way (the differences are not only "below the plan").
- Fees agreed separately are protected only by the owner unchecking them; a plan with several differing fees shows one group for each.
- `apply` depends on the `sync_open_invoices` behaviour; if that trigger changes, `FeeReadjustmentTest` must keep passing.
