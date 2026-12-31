-- Password recovery by e-mail (issue #223, ADR 0072): the e-mail each person registers in "Meu perfil" and the one-time
-- links sent to it. Only the API (secret key) reads or writes them: no policy and no grant.

create table profile_emails (
  user_id      uuid primary key references auth.users(id) on delete cascade,
  email        text not null check (email = lower(email) and length(email) <= 254),
  confirmed_at timestamptz,
  created_at   timestamptz not null default now()
);
alter table profile_emails enable row level security;
revoke all on profile_emails from anon, authenticated;

create table password_reset_tokens (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references auth.users(id) on delete cascade,
  purpose    text not null check (purpose in ('reset', 'confirm_email', 'change_email')),
  email      text not null,
  token_hash text not null unique,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at    timestamptz
);
create index password_reset_tokens_user_idx on password_reset_tokens (user_id, purpose, created_at desc);
alter table password_reset_tokens enable row level security;
revoke all on password_reset_tokens from anon, authenticated;
