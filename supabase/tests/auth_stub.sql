-- Minimal stand-in for Supabase's auth schema, so migrations run on a plain local PostgreSQL.
create schema auth;
create table auth.users (
  id uuid primary key, email text, raw_user_meta_data jsonb, email_confirmed_at timestamptz default now()
);
create table auth.sessions (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema public, auth to authenticated, anon;
-- Like Supabase, anon gets every table too; only RLS keeps it out.
alter default privileges in schema public grant all on tables to authenticated, anon;
alter default privileges in schema public grant all on sequences to authenticated;
