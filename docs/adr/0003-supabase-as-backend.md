# 0003. Supabase as backend

- Status: Accepted; how migrations are run superseded by 0013; server code for invites added by 0015; no custom server and direct access from the app superseded by 0033
- Date: 2026-12-06

## Context

The app needs a database, login, and rules for who sees what. The data is relational
(student, enrollment, monthly fee, payout), and the owner wants reports. Nobody wants to run a server.

Options considered: Supabase, Firebase (Firestore), a custom API server.

## Decision

Use Supabase: hosted PostgreSQL, Supabase Auth (e-mail and password), and the Flutter client
`supabase_flutter`. The schema lives in `supabase/migrations/`.

## Consequences

- No server to build or maintain; the free tier is enough to start.
- SQL makes reports and constraints easy (see ADR 0005).
- Security depends on database rules, since the app talks to the database directly (see ADR 0004).
- Some vendor dependency, mitigated because it is plain PostgreSQL and can be moved.
- Migrations are run by hand in the SQL Editor for now; the Supabase CLI can be adopted later.
