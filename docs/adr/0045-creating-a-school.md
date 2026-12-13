# 0045. A new school creates itself: sign-up, then `POST /schools`

- Status: Accepted
- Date: 2026-12-13

## Context

Issue #79. Until now the only school, "Educação Musical", was created by a migration, and the trigger on new logins made
the first login in the database its administrator and put every later login in the only school (ADR 0039). A second
school needs a way to be created, and that trigger would let any new login into someone else's school.

## Decision

- **Two steps.** On the login screen, **Criar minha escola** asks for name, e-mail and password and signs the person up
  in Supabase Auth (`signUp`, with the name in the user data). A login that belongs to no school sees **Criar minha
  escola** again on the home screen, now asking for the school's name and CNPJ, and the app calls `POST /schools`.
- **The API creates the school.** `SchoolService` holds the rules: it refuses a login that already has a role (409, one
  login belongs to one school, ADR 0041), validates the CNPJ and turns a repeated CNPJ into 409. Only the write itself is
  in SQL: `create_school(name, cnpj)` inserts the school and the caller's `owner` role. It is `security definer` because the
  API runs as the caller (ADR 0033), and under RLS a login without a school can't insert into `schools` or `user_roles`;
  opening that to every login with a policy would let anyone write roles. The function has no rules of its own: the
  database keeps only constraints (unique CNPJ, `check_user_role_school` for one school per login).
- **The CNPJ is required.** A school is a company: there is no independent teacher, everything belongs to a school. `create_school(name, cnpj)` stores the 14 digits, the service validates the check digits (`Cnpj`, and `isValidCnpj` in the app for early feedback), and a unique index keeps two schools from sharing one (the service answers 409). The column `tax_id` is renamed `cnpj`. It stays nullable only for the existing school, which gets its CNPJ in #80; ADR 0039's "CPF or CNPJ" no longer applies to new schools.
- **No more "first login is the owner".** `handle_new_user` only creates the profile (role `teacher`, a legacy column).
  A login gets a school only by `create_school` or by an invite (`join_teacher_school`). Tests that need a login already
  inside the school load `supabase/tests/test_logins.sql`; `create_school_test.sql` runs without it.
- **Sign-up is turned on in Supabase.** A login with no school sees no data (`current_school_id()` is null), so an open
  sign-up only creates empty logins. Production must use **Confirm e-mail**, so nobody registers an address that isn't theirs
  (for the e-mail link of an existing teacher, ADR 0015).

## Consequences

- Supabase's built-in e-mail sends only to the project's team, a few an hour (ADR 0043), so confirmation e-mails to
  strangers need an own SMTP before the first outside school signs up. Until then, only logins created in the
  dashboard or by invite work as before, and a sign-up from an outsider fails or never gets its e-mail.
- Abuse protection is Supabase's own rate limit on sign-ups and e-mails plus the confirmation. A captcha (Supabase
  supports Cloudflare Turnstile) is not in the app yet.
- Initial setup of the school (instruments, plans, teachers, plan templates) and editing its data are left to the existing screens and to #80.
