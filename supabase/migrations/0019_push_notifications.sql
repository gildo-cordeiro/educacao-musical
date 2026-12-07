-- Web Push notifications: each browser that allowed them, and the owner's daily money summary (issue #32, ADR 0030).

create table push_subscriptions (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references auth.users(id) on delete cascade,
  endpoint   text not null unique,
  p256dh     text not null,
  auth       text not null,
  created_at timestamptz not null default now()
);
alter table push_subscriptions enable row level security;
create policy own_subscriptions on push_subscriptions for select to authenticated using (user_id = auth.uid());
revoke all on push_subscriptions from anon;
revoke insert, update, delete on push_subscriptions from authenticated;

-- One phone can be used by two logins in turn, so saving moves the browser to whoever is logged in now.
create or replace function save_push_subscription(p_endpoint text, p_p256dh text, p_auth text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Entre no app para ativar as notificações';
  end if;
  if coalesce(p_endpoint, '') !~ '^https://' or coalesce(p_p256dh, '') = '' or coalesce(p_auth, '') = '' then
    raise exception 'Este navegador não enviou os dados das notificações';
  end if;
  insert into push_subscriptions (user_id, endpoint, p256dh, auth)
  values (auth.uid(), p_endpoint, p_p256dh, p_auth)
  on conflict (endpoint) do update
    set user_id = excluded.user_id, p256dh = excluded.p256dh, auth = excluded.auth, created_at = now();
end $$;

create or replace function delete_push_subscription(p_endpoint text) returns void
language sql security definer set search_path = public as $$
  delete from push_subscriptions where endpoint = p_endpoint and user_id = auth.uid();
$$;

revoke execute on function save_push_subscription(text, text, text) from public, anon;
grant execute on function save_push_subscription(text, text, text) to authenticated;
revoke execute on function delete_push_subscription(text) from public, anon;
grant execute on function delete_push_subscription(text) to authenticated;

-- The school's VAPID key pair, created by the push-notifications Edge Function on first use.
-- No policy: only the secret key (the Edge Function) reads it.
create table push_keys (
  id          int primary key default 1 check (id = 1),
  public_key  text not null,
  private_jwk jsonb not null,
  public_jwk  jsonb not null
);
alter table push_keys enable row level security;
revoke all on push_keys from anon, authenticated;

-- What the app passes to the browser when subscribing; null until the Edge Function creates the keys.
create or replace function vapid_public_key() returns text
language sql stable security definer set search_path = public as $$
  select public_key from push_keys;
$$;
revoke execute on function vapid_public_key() from public, anon;
grant execute on function vapid_public_key() to authenticated;

create or replace function brl(p_amount numeric) returns text
language sql immutable as $$
  select 'R$ ' || translate(to_char(p_amount, 'FM999,999,990.00'), ',.', '.,');
$$;

-- Days the summary was already handed out, so a second run on the same day sends nothing.
create table daily_summary_runs (day date primary key);
alter table daily_summary_runs enable row level security;
revoke all on daily_summary_runs from anon, authenticated;

-- What the Edge Function sends each morning: one notification per owner with a subscription,
-- only on days with something to say. Opens the current month first, since invoices are created on demand (ADR 0010).
-- The day is only marked once there is someone to send to, so a run before notifications are on doesn't use it up.
create or replace function daily_notifications() returns table (user_id uuid, title text, body text)
language plpgsql security definer set search_path = public as $$
declare
  v_today date := school_today();
  v_due_count int; v_due numeric;
  v_late_count int; v_late numeric;
  v_payouts_count int; v_payouts numeric;
  v_lines text[] := '{}';
begin
  if auth.uid() is not null then
    raise exception 'Só o envio automático pode gerar o resumo';
  end if;
  if exists (select 1 from daily_summary_runs where day = v_today)
     or not exists (select 1 from profiles p join push_subscriptions s on s.user_id = p.id where p.role = 'owner') then
    return;
  end if;
  perform generate_invoices(v_today);

  select count(*), coalesce(sum(amount), 0) into v_due_count, v_due
    from invoices where status = 'open' and due_date = v_today;
  select count(*), coalesce(sum(amount), 0) into v_late_count, v_late
    from invoices where status = 'open' and due_date < v_today;
  select count(*), coalesce(sum(amount), 0) into v_payouts_count, v_payouts
    from payouts where status = 'pending';

  if v_due_count > 0 then
    v_lines := v_lines || format('Vencem hoje: %s %s (%s)', v_due_count,
      case when v_due_count = 1 then 'mensalidade' else 'mensalidades' end, brl(v_due));
  end if;
  if v_late_count > 0 then
    v_lines := v_lines || format('Atrasadas: %s (%s)', v_late_count, brl(v_late));
  end if;
  if v_payouts_count > 0 then
    v_lines := v_lines || format('Repasses a pagar: %s (%s)', v_payouts_count, brl(v_payouts));
  end if;
  if cardinality(v_lines) = 0 then
    return;
  end if;
  insert into daily_summary_runs values (v_today) on conflict do nothing;
  if not found then
    return;
  end if;

  return query
  select p.id, 'Resumo do dia'::text, array_to_string(v_lines, E'\n')
    from profiles p
   where p.role = 'owner' and exists (select 1 from push_subscriptions s where s.user_id = p.id);
end $$;

revoke execute on function daily_notifications() from public, anon, authenticated;

-- The Edge Function uses the secret key (service_role). Supabase grants it everything by default; said here so a
-- change to those defaults can't silently stop the summary. The role doesn't exist on the local test database.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function daily_notifications() to service_role;
    grant select, insert, update on push_keys to service_role;
    grant select, delete on push_subscriptions to service_role;
  end if;
end $$;
