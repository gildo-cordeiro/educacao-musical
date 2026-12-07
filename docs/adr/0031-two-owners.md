# 0031. Two owners: the school owner and the developer

- Status: Accepted
- Date: 2026-12-07

## Context

The first login ever created becomes the owner (`handle_new_user`, migration 0001), and that was Gildo's, from testing. The school's real
owner needs the owner role to run the school from his iPhone (ADR 0029). Gildo needs to keep it to look into problems.
The owner prefers to log in with his phone, like teachers (ADR 0015), and there is no screen to change roles.

## Decision

Both are `owner`; `profiles.role` never limited it to one, and `is_owner()`, the screens and the daily summary
work for any owner. The school owner's login is created in the Supabase dashboard as `<digits>@tel.invalid`, the same
form the login screen builds from a typed phone, so the trigger makes it a teacher. Migration
`0020_school_owner_login.sql` then makes it an owner. It matches the phone with and without the leading 9, and fails
if neither login exists, so a missing login shows up as a red migrations run instead of a silent no-op.

This refines ADR 0015's "The owner keeps a real e-mail": Gildo's owner login is an e-mail, the school owner's a phone.

## Consequences

- Each owner gets the daily money summary on every phone or browser they saved (ADR 0030), Gildo included.
- Gildo keeps access to all the school's data, including finances and students' personal data.
- The school owner's phone number is in the repository (migration and its test); the repository is private.
- His password can't be reset by e-mail; it is changed in the Supabase dashboard.
- A new owner, or removing one, needs another migration until there is a screen for roles (multi-school, issue #79).
