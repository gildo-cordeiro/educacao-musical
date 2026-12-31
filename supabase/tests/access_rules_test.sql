\set ON_ERROR_STOP 1

-- What the owner, a teacher, a login with no teacher record and an anonymous caller can read and change (issue #19).

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'beto@test', null),
  ('00000000-0000-0000-0000-000000000004', 'new@test', null);

insert into teachers (profile_id, name, pix_key, payout_percentage) values
  ('00000000-0000-0000-0000-000000000002', 'Ana', 'pix-ana', 50),
  ('00000000-0000-0000-0000-000000000003', 'Beto', 'pix-beto', 40);
insert into guardians (name, cpf) values ('Mãe do Caio', '111'), ('Pai da Duda', '222');
insert into students (name, special_needs, guardian_id) values
  ('Caio', 'asma', (select id from guardians where cpf = '111')),
  ('Duda', 'TDAH', (select id from guardians where cpf = '222'));
insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day)
select s.id, 1, t.id, 1, 60, 10
  from (values ('Caio', 'Ana'), ('Duda', 'Beto')) v(student, teacher)
  join students s on s.name = v.student join teachers t on t.name = v.teacher;
insert into slots (teacher_id, room_id, weekday, start_time)
select id, id, 1, '10:00' from teachers;
insert into enrollment_slots
select e.id, s.id from enrollments e join slots s on s.teacher_id = e.teacher_id;
insert into lessons (slot_id, date, teacher_id, room_id, start_time)
select id, school_today() - 7, teacher_id, room_id, start_time from slots;
insert into attendance (lesson_id, student_id)
select l.id, e.student_id from lessons l join enrollment_slots es on es.slot_id = l.slot_id
  join enrollments e on e.id = es.enrollment_id;
insert into leads (name, teacher_id) select 'Lead de ' || name, id from teachers;
update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix';

create temp table ids as select
  (select id from teachers where name = 'Ana') as ana,
  (select id from teachers where name = 'Beto') as beto,
  (select id from slots where teacher_id = (select id from teachers where name = 'Beto')) as beto_slot,
  (select id from lessons where slot_id = (select s.id from slots s join teachers t on t.id = s.teacher_id where t.name = 'Beto')) as beto_lesson,
  (select id from lessons where slot_id = (select s.id from slots s join teachers t on t.id = s.teacher_id where t.name = 'Ana')) as ana_lesson,
  (select id from enrollments where teacher_id = (select id from teachers where name = 'Ana')) as ana_enrollment,
  (select id from students where name = 'Duda') as duda;
grant select on ids to authenticated, anon;

create function pg_temp.denied(p_sql text) returns boolean language plpgsql as $$
begin
  execute p_sql;
  return false;
exception when insufficient_privilege then
  return true;
end $$;

create function pg_temp.affected(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

create function pg_temp.error_of(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlerrm;
end $$;

do $$
declare
  v_missing text;
begin
  select string_agg(c.relname, ', ') into v_missing
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity;
  assert v_missing is null, 'tables without RLS: ' || v_missing;

  select string_agg(c.relname, ', ') into v_missing
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r'
     and not exists (select 1 from pg_policy p where p.polrelid = c.oid and p.polname = 'owner_all')
     -- Not school data: each login's own browsers, and tables only the push Edge Function (secret key) uses.
     -- Schools and user roles change only through functions. Recovery e-mails and their links are the API's alone.
     and c.relname not in ('push_subscriptions', 'push_keys', 'daily_summary_runs', 'schools', 'user_roles',
                           'profile_emails', 'password_reset_tokens');
  assert v_missing is null, 'tables without the owner policy: ' || v_missing;

  select string_agg(c.relname, ', ') into v_missing
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'v'
     and not coalesce(c.reloptions @> array['security_invoker=true'], false)
     and c.relname not in ('teacher_enrollments', 'teacher_guardians');
  assert v_missing is null, 'views that bypass RLS: ' || v_missing;

  -- A security definer function skips RLS, so only the helpers the policies use may be callable
  -- without a login; anything else must check the caller and be revoked from anon.
  select string_agg(p.oid::regprocedure::text, ', ') into v_missing
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef
     and p.prorettype <> 'trigger'::regtype
     and has_function_privilege('anon', p.oid, 'execute')
     and p.proname not in ('is_owner', 'my_teacher_id', 'is_my_student', 'is_my_slot');
  assert v_missing is null, 'security definer functions open to anon: ' || v_missing;

  -- Each of these checks the caller and has a case below; a new one must join the list with its own case.
  select string_agg(p.oid::regprocedure::text, ', ') into v_missing
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef
     and p.prorettype <> 'trigger'::regtype
     and has_function_privilege('authenticated', p.oid, 'execute')
     and p.proname not in ('is_owner', 'my_teacher_id', 'is_my_student', 'is_my_slot', 'current_school_id', 'is_in_my_school',
       'save_teacher', 'link_teacher_login', 'check_teacher_invite', 'teacher_emails',
       'generate_invoices', 'test_save_enrollment', 'set_my_name', 'test_generate_lessons',
       'schedule_makeup', 'unschedule_makeup',
       'save_push_subscription', 'delete_push_subscription', 'vapid_public_key',
       'teacher_allowed', 'my_payout_groups', 'my_payout_details', 'student_booked_spans', 'teacher_name_of', 'slot_taken_spots', 'clear_untouched_lessons_of_slot',
       'teacher_invoices', 'school_payout_groups',
       'teacher_directory', 'teacher_directory_instruments', 'teacher_save', 'teacher_remove');
  assert v_missing is null, 'security definer functions without an access case: ' || v_missing;
end $$;

set role anon;

do $$
declare
  t text;
  n int;
begin
  foreach t in array array['profiles','instruments','rooms','plans','teachers','teacher_instruments',
    'guardians','students','leads','enrollments','slots','enrollment_slots','lessons','attendance',
    'invoices','invoices_with_status','payouts','holidays'] loop
    execute format('select count(*) from %I', t) into n;
    assert n = 0, format('anon reads %s', t);
  end loop;
  assert pg_temp.denied('select * from schools') and pg_temp.denied('select * from user_roles')
     and pg_temp.denied('select current_school_id()'), 'anon cannot read schools or roles';
  assert pg_temp.denied('insert into rooms (name) values (''Sala anon'')'), 'anon cannot write';
  assert pg_temp.denied('select * from teacher_enrollments') and pg_temp.denied('select * from teacher_guardians'),
    'anon cannot read the teacher views';
  assert pg_temp.denied('select test_generate_lessons(current_date)'), 'anon cannot create lessons';
  assert pg_temp.denied('select schedule_makeup(1, 1, current_date, ''10:00'', 1)')
     and pg_temp.denied('select unschedule_makeup(1, 1)'), 'anon cannot schedule make-ups';
  assert pg_temp.denied('select * from push_subscriptions') and pg_temp.denied('select * from push_keys')
     and pg_temp.denied('select vapid_public_key()')
     and pg_temp.denied('select save_push_subscription(''https://x'', ''k'', ''a'')')
     and pg_temp.denied('select delete_push_subscription(''https://x'')')
     and pg_temp.denied('select * from daily_notifications()'), 'anon cannot touch push notifications';
  assert pg_temp.denied('select * from teacher_permissions') and pg_temp.denied('select teacher_allowed(''own_payouts'', true)')
     and pg_temp.denied('select * from my_payout_groups(current_date)')
     and pg_temp.denied('select * from my_payout_details(current_date)')
     and pg_temp.denied('select * from student_booked_spans(1, 1, 0)') and pg_temp.denied('select teacher_name_of(1)') and pg_temp.denied('select slot_taken_spots(1, 0)') and pg_temp.denied('select clear_untouched_lessons_of_slot(1, null)')
     and pg_temp.denied('select * from teacher_invoices(null, null)') and pg_temp.denied('select * from school_payout_groups(current_date)')
     and pg_temp.denied('select * from teacher_directory()') and pg_temp.denied('select * from teacher_directory_instruments()')
     and pg_temp.denied('select teacher_save(null, ''X'', null, true, ''{}'')') and pg_temp.denied('select teacher_remove(1)'), 'anon cannot read teacher permissions, payouts or bookings';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v ids := (select ids from ids);
begin
  assert not is_owner(), 'Ana is a teacher';

  assert (select array_agg(name) from schools) = '{"Educação Musical"}', 'a teacher reads their school';
  assert (select array_agg(role::text) from user_roles) = '{teacher}', 'a teacher reads only their own role';
  assert pg_temp.denied('insert into user_roles (school_id, user_id, role) select school_id, user_id, ''owner'' from user_roles')
     and pg_temp.denied('update user_roles set role = ''owner''') and pg_temp.denied('update schools set name = ''X''')
     and pg_temp.denied('insert into schools (name) values (''Outra'')'), 'a teacher cannot change schools or roles';

  assert (select count(*) from profiles) = 1, 'a teacher sees only their own profile';
  assert pg_temp.affected('update profiles set role = ''owner''') = 0, 'a teacher cannot promote themselves';

  assert (select count(*) from teachers) = 1, 'a teacher sees only their own teacher record';
  assert not exists (select 1 from teachers where pix_key = 'pix-beto' or payout_percentage = 40),
    'no other teacher''s Pix key or payout percentage';
  assert pg_temp.affected('update teachers set payout_percentage = 90') = 0,
    'a teacher cannot change their payout percentage';

  assert (select count(*) from invoices) = 0, 'a teacher reads no invoices';
  assert (select count(*) from invoices_with_status) = 0, 'a teacher reads no invoices through the view';
  assert (select count(*) from payouts) = 0, 'a teacher reads no payouts, not even their own';
  assert pg_temp.denied(format(
    'insert into invoices (enrollment_id, reference_month, due_date, amount) values (%s, ''2030-01-01'', ''2030-01-10'', 1)',
    v.ana_enrollment)), 'a teacher cannot create invoices';
  assert pg_temp.affected('update invoices set status = ''open''') = 0, 'a teacher cannot change invoices';
  assert pg_temp.affected('delete from payouts') = 0, 'a teacher cannot delete payouts';
  assert pg_temp.denied(format('insert into payouts (teacher_id, invoice_id, amount) values (%s, 1, 999)', v.ana)),
    'a teacher cannot create payouts';
  assert pg_temp.denied(format(
    'select ensure_first_invoice(row(%s, 1, 1, %s, 1, 1, ''2030-01-01'', 10, ''active'', now(), 1)::enrollments)',
    v.ana_enrollment, v.ana)), 'a teacher cannot create invoices through the invoice helper';

  assert (select array_agg(name) from students) = '{Caio}', 'a teacher sees only their own students';
  assert (select count(*) from guardians) = 0 and (select count(*) from enrollments) = 0,
    'a teacher reads guardians and enrollments only through the teacher views';
  assert (select array_agg(name) from teacher_guardians) = '{"Mãe do Caio"}',
    'a teacher sees only their students'' guardians';
  assert (select array_agg(id) from teacher_enrollments) = array[v.ana_enrollment],
    'a teacher sees only their own enrollments';
  assert not exists (select 1 from information_schema.columns
                      where (table_name, column_name) in (('teacher_enrollments', 'monthly_fee'), ('teacher_guardians', 'cpf'))),
    'the teacher views leave out the monthly fee and the CPF';
  assert pg_temp.denied('update teacher_enrollments set due_day = 1'), 'the teacher views are read-only';
  assert pg_temp.affected('update enrollments set monthly_fee = 1') = 0, 'a teacher cannot change enrollments';
  assert pg_temp.denied(format(
    'insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day) values (%s, 1, %s, 1, 1, 1)',
    v.duda, v.ana)), 'a teacher cannot enroll students';
  assert pg_temp.affected('update students set active = false') = 0, 'a teacher cannot change students';

  assert (select count(*) from slots) = 1, 'a teacher sees only their own slots';
  assert (select count(*) from enrollment_slots) = 1, 'a teacher sees only their own slots'' students';
  assert (select array_agg(id) from lessons) = array[v.ana_lesson], 'a teacher sees only their own lessons';
  assert (select count(*) from attendance) = 1, 'a teacher sees only their own lessons'' attendance';
  assert pg_temp.denied(format(
    'insert into lessons (slot_id, date, teacher_id, room_id, start_time) values (%s, ''2026-12-14'', %s, 1, ''10:00'')',
    v.beto_slot, v.beto)), 'a teacher cannot add lessons to another teacher''s slot';
  assert pg_temp.denied(format('insert into attendance (lesson_id, student_id) values (%s, %s)', v.beto_lesson, v.duda)),
    'a teacher cannot record attendance in another teacher''s lesson';
  assert pg_temp.affected(format('update lessons set report = ''ok'' where id = %s', v.ana_lesson)) = 1,
    'a teacher writes the report of their own lesson';
  assert pg_temp.affected(format('update attendance set status = ''present'' where lesson_id = %s', v.ana_lesson)) = 1,
    'a teacher marks attendance in their own lesson';
  assert pg_temp.affected(format('update attendance set status = ''present'' where lesson_id = %s', v.beto_lesson)) = 0,
    'a teacher cannot mark attendance in another teacher''s lesson';
  -- Lessons and their students come from generate_lessons (ADR 0021), make-ups from schedule_makeup (ADR 0023).
  assert pg_temp.error_of(format('select schedule_makeup(%s, %s, school_today() + 1, ''10:00'', 1)', v.beto_lesson, v.duda))
    = 'Aula não encontrada.', 'a teacher cannot schedule a make-up for another teacher''s lesson';
  assert pg_temp.error_of(format('select unschedule_makeup(%s, %s)', v.beto_lesson, v.duda)) = 'Aula não encontrada.',
    'a teacher cannot undo another teacher''s make-up';
  assert pg_temp.denied(format(
    'insert into lessons (slot_id, date, teacher_id, room_id, start_time) values (null, ''2026-12-14'', %s, 1, ''10:00'')',
    v.ana)), 'a teacher cannot add lessons, even their own';
  assert pg_temp.denied(format('insert into attendance (lesson_id, student_id) select %s, id from students', v.ana_lesson)),
    'a teacher cannot add students to their own lesson';
  -- Any login may open a day: it creates every teacher's lessons, and RLS still shows only their own.
  perform test_generate_lessons(school_today() + (8 - extract(isodow from school_today())::int));
  assert (select count(*) from lessons where date > school_today()) = 1, 'generate_lessons shows a teacher only their own';

  assert (select array_agg(name) from leads) = '{"Lead de Ana"}', 'a teacher sees only their own trial classes';
  assert pg_temp.affected('update leads set status = ''attended'' where name = ''Lead de Beto''') = 0,
    'a teacher cannot update another teacher''s trial class';

  assert (select count(*) from instruments) > 0 and (select count(*) from rooms) > 0
     and (select count(*) from plans) > 0, 'a teacher reads the catalog';
  assert pg_temp.denied('insert into rooms (name) values (''Sala 9'')'), 'a teacher cannot change the catalog';
  assert pg_temp.affected('update plans set standard_price = 1') = 0, 'a teacher cannot change prices';
  assert pg_temp.denied(format('insert into teacher_instruments values (%s, 2)', v.ana)),
    'a teacher cannot change their instruments';

  assert (select count(*) from teacher_emails()) = 0, 'teacher_emails is owner-only';
  assert pg_temp.error_of('select generate_invoices(current_date)') like 'Só o dono%', 'generate_invoices is owner-only';
  assert pg_temp.error_of(format('select test_save_enrollment(null, %s, 1, %s, 1, 60, current_date, 10, ''active'', array[%s])',
    v.duda, v.ana, v.beto_slot)) like 'Só o dono%', 'save_enrollment is owner-only';
  assert pg_temp.error_of(format('select link_teacher_login(%s, ''new@test'')', v.beto)) like 'Só o dono%',
    'link_teacher_login is owner-only';
  assert pg_temp.error_of(format('select check_teacher_invite(%s, ''new@test'')', v.beto)) like 'Só o dono%',
    'check_teacher_invite is owner-only';
  assert pg_temp.error_of(format('select save_teacher(%s, ''Beto'', null, ''mine'', 100, true, null, null)', v.beto))
    like 'Só o dono%', 'save_teacher is owner-only';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000004';

do $$
declare
  t text;
  n int;
begin
  assert not is_owner() and my_teacher_id() is null, 'a new login is neither owner nor a linked teacher';
  -- Push subscriptions belong to whoever is logged in; the cases are in push_notifications_test.sql.
  perform save_push_subscription('https://push.example/new', 'k', 'a');
  assert (select count(*) from push_subscriptions) = 1, 'any login can turn on notifications for itself';
  assert pg_temp.denied('select * from push_keys') and pg_temp.denied('select * from daily_summary_runs')
     and pg_temp.denied('select * from daily_notifications()'), 'logins cannot read the push keys or run the summary';
  foreach t in array array['teachers','guardians','students','leads','enrollments','slots',
    'enrollment_slots','lessons','attendance','invoices','payouts','teacher_enrollments','teacher_guardians'] loop
    execute format('select count(*) from %I', t) into n;
    assert n = 0, format('a login with no teacher record reads %s', t);
  end loop;
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  assert is_owner(), 'the first login is the owner';
  assert (select count(*) from user_roles) = 1, 'not even the owner reads other logins'' roles';
  assert pg_temp.denied('update schools set name = ''X''') and pg_temp.denied('delete from user_roles'),
    'not even the owner changes schools or roles directly';
  assert (select count(*) from profiles) = 4, 'the owner sees every profile';
  assert (select count(*) from teachers where pix_key is not null) = 2, 'the owner sees every Pix key';
  assert (select count(*) from students) = 2, 'the owner sees every student';
  assert (select count(*) from guardians where cpf is not null) = 2, 'the owner sees every CPF';
  assert (select count(*) from enrollments where monthly_fee > 0) = 2, 'the owner sees every monthly fee';
  assert (select count(*) from invoices_with_status) = 2, 'the owner sees every invoice';
  assert (select count(*) from payouts) = 2, 'the owner sees every payout';
  assert (select count(*) from push_subscriptions) = 0, 'not even the owner sees other logins'' browsers';
  assert (select count(*) from lessons) = 4 and (select count(*) from attendance) = 4, 'the owner sees every lesson';
  assert pg_temp.affected('update payouts set status = ''paid'', paid_on = current_date') = 2, 'the owner pays teachers';
  update enrollments set status = 'ended' where id = (select ana_enrollment from ids);
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from students) = 0 and (select count(*) from teacher_guardians) = 0
     and (select count(*) from teacher_enrollments) = 1,
    'once the enrollment ends, the teacher no longer sees the student or their health notes';
end $$;

\echo 'access_rules_test: OK'
