\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (profile_id, name, pix_key, payout_percentage)
values ('00000000-0000-0000-0000-000000000002', 'Ana', 'pix-ana', 50);
insert into students (name) values ('Bia'), ('Caio'), ('Duda');
insert into push_keys (public_key, private_jwk, public_jwk) values ('BPublic', '{}', '{}');

do $$
begin
  assert brl(1234.5) = 'R$ 1.234,50', 'money in Brazilian format';
  assert brl(0) = 'R$ 0,00', 'zero keeps the cents';
end $$;

set role authenticated;

-- Subscriptions: saved for whoever is logged in, readable and removable only by them.
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$
begin
  assert vapid_public_key() = 'BPublic', 'logged-in users read the public key';
  perform save_push_subscription('https://push.example/ana', 'k', 'a');
  assert (select count(*) from push_subscriptions) = 1, 'teacher sees her own subscription';
  begin
    perform save_push_subscription('http://insecure', 'k', 'a');
    raise exception 'expected a non-https endpoint to fail';
  exception when raise_exception then
    if sqlerrm not like 'Este navegador%' then raise; end if;
  end;
  begin
    insert into push_subscriptions (user_id, endpoint, p256dh, auth)
    values ('00000000-0000-0000-0000-000000000001', 'https://push.example/x', 'k', 'a');
    raise exception 'expected a direct insert to fail';
  exception when insufficient_privilege then null;
  end;
  begin
    perform * from push_keys;
    raise exception 'expected push_keys to be unreadable';
  exception when insufficient_privilege then null;
  end;
  begin
    perform * from daily_notifications();
    raise exception 'expected a logged-in user not to run the summary';
  exception when insufficient_privilege then null;
  end;
end $$;

-- The owner logs in on the same phone: the subscription moves to them.
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
do $$
begin
  perform save_push_subscription('https://push.example/ana', 'k2', 'a2');
  assert (select user_id from push_subscriptions) = '00000000-0000-0000-0000-000000000001', 'moved to the owner';
  assert (select p256dh from push_subscriptions) = 'k2', 'with the new keys';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$
begin
  assert (select count(*) from push_subscriptions) = 0, 'the teacher no longer sees it';
  perform delete_push_subscription('https://push.example/ana');
end $$;

reset role;
reset request.jwt.claim.sub;
do $$ begin assert (select count(*) from push_subscriptions) = 1, 'the teacher could not delete the owner''s subscription'; end $$;

do $$
declare
  v_today date := school_today();
  v_month date := date_trunc('month', school_today())::date;
  v_row record;
  v_count int := 0;
begin
  assert not exists (select 1 from daily_notifications()), 'quiet day sends nothing';
  assert not exists (select 1 from daily_summary_runs), 'and leaves the day open for a later run';

  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, start_date, due_day)
  select s.id, 1, (select id from teachers), 1, 100, v_month - interval '2 months', 1
    from students s;
  delete from invoices;
  insert into invoices (enrollment_id, reference_month, due_date, amount, status, paid_on, payment_method)
  select e.id, v_month, v.due, v.amount, v.status::invoice_status, v.paid_on, v.method::payment_method
    from (values ('Bia', v_today, 150, 'open', null::date, null),
                 ('Caio', v_today - 3, 120, 'open', null, null),
                 ('Duda', v_today - 1, 100, 'paid', v_today, 'pix')) v(student, due, amount, status, paid_on, method)
    join students s on s.name = v.student join enrollments e on e.student_id = s.id;

  delete from push_subscriptions;
  assert not exists (select 1 from daily_notifications()), 'no owner phone, nothing to send';
  assert not exists (select 1 from daily_summary_runs), 'and the day is still open once the owner turns them on';
  insert into push_subscriptions (user_id, endpoint, p256dh, auth)
  values ('00000000-0000-0000-0000-000000000001', 'https://push.example/owner', 'k', 'a');

  for v_row in select * from daily_notifications() loop
    v_count := v_count + 1;
    assert v_row.user_id = '00000000-0000-0000-0000-000000000001', 'sent to the owner only';
    assert v_row.title = 'Resumo do dia', 'title';
    assert v_row.body = E'Vencem hoje: 1 mensalidade (R$ 150,00)\nAtrasadas: 1 (R$ 120,00)\nRepasses a pagar: 1 (R$ 50,00)',
      format('body was %s', v_row.body);
  end loop;
  assert v_count = 1, 'one notification for the one owner with a subscription';
  assert not exists (select 1 from daily_notifications()), 'a second run on the same day sends nothing';
  assert (select count(*) from invoices where reference_month = v_month) = 3,
    'the month was opened without duplicating invoices';
end $$;

\echo 'push_notifications_test: OK'
