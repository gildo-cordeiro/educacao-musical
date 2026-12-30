# 0056. A faster and smoother site: read cache, one session statement, soft borders

- Status: Accepted
- Date: 2026-12-30

## Context

The owner found the React site slow to show data and stiff to use (issue #166). Three causes:

- The database (Supabase, us-west-2) is far from the API (Cloud Run, São Paulo), and every authenticated request made about seven round trips, counting its own query: `set local role`, `statement_timeout`, the claims, the roles, the school, the work and the commit.
- The site asked `GET /profile` before any screen data, and every screen change read everything again, showing the skeleton each time.
- No transitions, no feedback on hover or press, and dark 1.5 px borders on every card, field and button.

## Decision

- **API:** the role, the timeout, the claims and the `x-role` header are set in one `select set_config(...)` statement, and `sql.caller` reads the roles and the school in one query. A request now needs about four round trips. The database stayed in us-west-2 then; [ADR 0058](0058-database-moved-to-sao-paulo.md) moved it to sa-east-1.
- **Site, reads:** `ApiClient.get` keeps answers for 30 seconds, per active role and path, and shares a read already in flight. Any write clears everything, and so does switching profile, signing out or signing in with another account. An answer that was still in flight when the cache was cleared is not stored. Switching profile also remounts the screen, and a path the new profile may not open sends it to its first screen.
- **Site, profile:** the last `GET /profile` is kept in `localStorage` per login, so screens load while the fresh one arrives. The API still decides every permission on each request; the stored profile only chooses which `X-Role` to send.
- **Site, look:** card and list borders use `line` (13 % ink), field outlines use `line-strong` (50 % ink, about 3.5:1 against the background) and secondary buttons a 25 % ink outline, both from `src/index.css`; cards get a light shadow and gold buttons have no border. This replaces the 1.5 px ink borders of ADR 0052 and ADR 0054. The classes live in `components/ui/`, so a `shadcn add --overwrite` of a component brings the old borders back. Screens fade in, list rows come in one after another, buttons sink when pressed and the menu moves on hover. `prefers-reduced-motion` turns the animations off.

## Consequences

- Going back to a screen within 30 seconds is instant. Data changed by someone else can be up to 30 seconds old.
- Card borders are about 1.3:1 against the background; cards are not controls, so WCAG's 3:1 for control boundaries does not apply to them. Field outlines meet it, and the focus ring stays dark.
- The wrapper statement depends on `set_config('role', ...)` behaving like `set local role`, which `UserDatabaseTest` checks together with the timeout ending with the transaction.
