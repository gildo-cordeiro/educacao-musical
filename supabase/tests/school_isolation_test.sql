\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-00000000000a', 'admin-a@test', null),
  ('00000000-0000-0000-0000-0000000000a1', 'ana@test', null),
  ('00000000-0000-0000-0000-0000000000a2', 'gil@test', null);

insert into schools (name) values ('Escola B');

insert into auth.users values
  ('00000000-0000-0000-0000-00000000000b', 'admin-b@test', null),
  ('00000000-0000-0000-0000-0000000000b1', 'bia@test', null);

create temp table ids (a bigint, b bigint, ana bigint, gil bigint, bia bigint, a_student bigint, b_student bigint,
                       a_enrollment bigint, b_enrollment bigint, a_lesson bigint, b_lesson bigint,
                       a_payout bigint, b_payout bigint, b_room bigint, b_instrument bigint, b_plan bigint);
grant select on ids to authenticated;

create function pg_temp.error_of(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlerrm;
end $$;

create function pg_temp.affected(p_sql text) returns int language plpgsql as $$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

do $$
declare
  v ids;
  v_slot bigint;
begin
  v.a := (select id from schools where name <> 'Escola B');
  v.b := (select id from schools where name = 'Escola B');
  update profiles set role = 'owner' where id = '00000000-0000-0000-0000-00000000000b';
  insert into user_roles (school_id, user_id, role) values
    (v.b, '00000000-0000-0000-0000-00000000000b', 'owner'),
    (v.b, '00000000-0000-0000-0000-0000000000b1', 'teacher'),
    (v.a, '00000000-0000-0000-0000-0000000000a2', 'owner');

  insert into rooms (name, school_id) values ('Sala B', v.b) returning id into v.b_room;
  insert into instruments (name, school_id) values ('Flauta B', v.b) returning id into v.b_instrument;
  insert into plans (name, classes_per_week, drums_price, standard_price, school_id)
  values ('Plano B', 1, 100, 100, v.b) returning id into v.b_plan;

  insert into teachers (name, payout_percentage, school_id) values ('Ana', 50, v.a) returning id into v.ana;
  insert into teachers (name, payout_percentage, school_id) values ('Gil', 50, v.a) returning id into v.gil;
  insert into teachers (name, payout_percentage, school_id) values ('Bia', 50, v.b) returning id into v.bia;
  perform link_teacher_login(v.ana, 'ana@test');
  perform link_teacher_login(v.gil, 'gil@test');
  perform link_teacher_login(v.bia, 'bia@test');

  insert into students (name, school_id) values ('Caio', v.a) returning id into v.a_student;
  insert into students (name, school_id) values ('Duda', v.b) returning id into v.b_student;

  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day, school_id)
  values (v.a_student, 1, v.ana, 1, 60, 10, v.a) returning id into v.a_enrollment;
  insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day, school_id)
  values (v.b_student, v.b_instrument, v.bia, v.b_plan, 80, 10, v.b) returning id into v.b_enrollment;

  insert into slots (teacher_id, room_id, weekday, start_time, school_id)
  values (v.ana, 1, 1, '10:00', v.a) returning id into v_slot;
  insert into enrollment_slots (enrollment_id, slot_id) values (v.a_enrollment, v_slot);
  insert into lessons (slot_id, date, teacher_id, room_id, start_time)
  values (v_slot, school_today() - 7, v.ana, 1, '10:00') returning id into v.a_lesson;
  insert into attendance (lesson_id, student_id, status) values (v.a_lesson, v.a_student, 'absent_makeup');

  insert into slots (teacher_id, room_id, weekday, start_time, school_id)
  values (v.bia, v.b_room, 1, '10:00', v.b) returning id into v_slot;
  insert into enrollment_slots (enrollment_id, slot_id) values (v.b_enrollment, v_slot);
  insert into lessons (slot_id, date, teacher_id, room_id, start_time)
  values (v_slot, school_today() - 7, v.bia, v.b_room, '10:00') returning id into v.b_lesson;
  insert into attendance (lesson_id, student_id, status) values (v.b_lesson, v.b_student, 'absent_makeup');

  insert into leads (name, teacher_id, school_id) values ('Lead A', v.ana, v.a), ('Lead B', v.bia, v.b);
  insert into holidays (date, name, school_id) values ('2026-12-25', 'Natal A', v.a), ('2026-12-25', 'Natal B', v.b);

  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix';
  v.a_payout := (select id from payouts where school_id = v.a);
  v.b_payout := (select id from payouts where school_id = v.b);
  insert into ids select v.*;
end $$;

do $$
declare
  v ids := (select ids from ids);
begin
  assert pg_temp.error_of(format(
    'insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day, school_id)
     values (%s, %s, %s, %s, 80, 10, %s)', v.a_student, v.b_instrument, v.bia, v.b_plan, v.b))
    = 'Cadastro não encontrado.', 'a row cannot point to a record of another school';
  assert pg_temp.error_of(format('update slots set room_id = 1 where teacher_id = %s', v.bia))
    = 'Cadastro não encontrado.', 'nor be changed to point to one';
  assert pg_temp.error_of(format('insert into enrollment_slots (enrollment_id, slot_id) values (%s, (select id from slots where teacher_id = %s))',
    v.b_enrollment, v.ana)) = 'Cadastro não encontrado.', 'a child row cannot join records of two schools';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000b';

do $$
declare
  v ids := (select ids from ids);
  t text;
  n int;
begin
  assert current_school_id() = v.b and is_owner(), 'the administrator of B, with one role, needs no header';
  foreach t in array array['teachers', 'students', 'guardians', 'enrollments', 'enrollment_slots', 'slots', 'lessons',
                           'attendance', 'invoices', 'payouts', 'leads', 'holidays', 'instruments', 'rooms', 'plans',
                           'teacher_instruments'] loop
    execute format('select count(*) from %I where school_id <> %s', t, v.b) into n;
    assert n = 0, format('the administrator of B reads %s of another school', t);
  end loop;
  assert (select count(*) from profiles) = 2, 'the administrator of B reads only the profiles of B';
  assert (select count(*) from invoices_with_status) = 1, 'and only the invoices of B';

  assert pg_temp.affected(format('update students set name = ''X'' where id = %s', v.a_student)) = 0
     and pg_temp.affected(format('delete from leads where school_id = %s', v.a)) = 0
     and pg_temp.affected(format('update profiles set name = ''X'' where id = %L', '00000000-0000-0000-0000-00000000000a')) = 0,
    'nor changes or deletes them';

  assert (select count(*) from teacher_emails()) = 1, 'teacher_emails lists only the teachers of B';
  assert mark_payouts_paid(array[v.a_payout], current_date) = 0, 'a payout of A is not paid from B';
  assert pg_temp.error_of(format('select undo_payout_payment(%s)', v.a_payout)) = 'Repasse não encontrado.',
    'nor undone';
  assert pg_temp.error_of(format('select * from check_teacher_invite(%s, ''x@test'')', v.ana)) = 'Professor não encontrado',
    'a teacher of A cannot be invited from B';
  assert pg_temp.error_of(format('select link_teacher_login(%s, ''bia@test'')', v.ana)) = 'Professor não encontrado',
    'nor linked';
  assert pg_temp.error_of(format('select save_teacher(%s, ''X'', null, null, 50, true, null, null)', v.ana))
    = 'Professor não encontrado', 'nor changed';
  assert pg_temp.error_of(format('select schedule_makeup(%s, %s, school_today() + 1, ''15:00'', 1)', v.a_lesson, v.a_student))
    = 'Aula não encontrada.', 'a lesson of A cannot get a make-up from B';
  assert pg_temp.error_of(format('select unschedule_makeup(%s, %s)', v.a_lesson, v.a_student))
    = 'Aula não encontrada.', 'nor lose one';

  perform generate_lessons(school_today() + (8 - extract(isodow from school_today())::int));
  assert not exists (select 1 from lessons where date > school_today() and school_id <> v.b),
    'generating lessons from B creates none in A';
end $$;

reset role;

do $$
declare
  v ids := (select ids from ids);
begin
  assert (select count(*) from lessons where date > school_today()) = 1, 'only the lesson of B was generated';
  assert (select count(*) from payouts where status = 'paid') = 0, 'the payout of A stayed pending';
  assert (select name from students where id = v.a_student) = 'Caio', 'and the student of A unchanged';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000b1';

do $$
declare
  v ids := (select ids from ids);
begin
  assert my_teacher_id() = v.bia, 'the teacher of B is Bia';
  assert (select count(*) from lessons) = 2 and not exists (select 1 from lessons where school_id <> v.b),
    'the teacher of B reads only her lessons in B';
  assert (select count(*) from instruments where school_id <> v.b) = 0 and (select count(*) from rooms) = 1,
    'and only the catalog of B';
  set local request.headers = '{"x-role": "owner"}';
  assert not is_owner() and my_teacher_id() is null, 'a teacher who sends the administrator role gets no role';
  assert (select count(*) from students) = 0, 'and reads nothing';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a2';

do $$
declare
  v ids := (select ids from ids);
begin
  assert not is_owner() and my_teacher_id() is null, 'with two roles and no header there is no active role';
  assert (select count(*) from students) = 0 and (select count(*) from lessons) = 0, 'and nothing to read';
  assert pg_temp.error_of('select generate_invoices(current_date)') = 'Só o dono pode gerar mensalidades'
     and pg_temp.error_of('select generate_lessons(current_date)') = 'Seu login não tem um perfil ativo nesta escola.',
    'nor to do';
  assert current_school_id() = v.a, 'the school is still known';

  set local request.headers = '{"x-role": "owner"}';
  assert is_owner() and my_teacher_id() is null, 'with the administrator role the login is an administrator only';
  assert (select count(*) from students) = 1 and (select count(*) from payouts) = 1, 'and reads the school A';
end $$;

do $$
declare
  v ids := (select ids from ids);
begin
  set local request.headers = '{"x-role": "teacher"}';
  assert not is_owner() and my_teacher_id() = v.gil, 'with the teacher role the login is a teacher only';
  assert (select count(*) from payouts) = 0 and (select count(*) from enrollments) = 0
     and (select count(*) from students) = 0, 'and sees no payouts, fees or other teachers'' students';
  assert (select count(*) from rooms) > 0, 'but reads the catalog of A';
end $$;

reset role;
update user_roles set left_at = now()
 where user_id = '00000000-0000-0000-0000-0000000000a2' and role = 'teacher';
set role authenticated;

do $$
begin
  set local request.headers = '{"x-role": "teacher"}';
  assert not is_owner() and my_teacher_id() is null, 'an ended role is no active role';
  set local request.headers = '{"x-role": "coordinator"}';
  assert not is_owner() and my_teacher_id() is null, 'nor a role that does not exist';
  set local request.headers = '';
  assert is_owner(), 'with one role left, the login uses it without a header';
end $$;

reset role;
reset request.jwt.claim.sub;

insert into push_subscriptions (user_id, endpoint, p256dh, auth) values
  ('00000000-0000-0000-0000-00000000000a', 'https://push/a', 'k', 'a'),
  ('00000000-0000-0000-0000-00000000000b', 'https://push/b', 'k', 'a');

do $$
declare
  v ids := (select ids from ids);
  r record;
  n int := 0;
begin
  delete from daily_summary_runs;
  for r in select * from daily_notifications() loop
    n := n + 1;
    if r.user_id = '00000000-0000-0000-0000-00000000000a' then
      assert r.body = 'Repasses a pagar: 1 (R$ 30,00)', 'the administrator of A gets the summary of A: ' || r.body;
    elsif r.user_id = '00000000-0000-0000-0000-00000000000b' then
      assert r.body = 'Repasses a pagar: 1 (R$ 40,00)', 'the administrator of B gets the summary of B: ' || r.body;
    else
      assert false, 'only administrators with a browser get the summary';
    end if;
  end loop;
  assert n = 2, 'one summary for each administrator';
  assert (select count(*) from daily_summary_runs) = 2, 'and one run for each school';
end $$;

\echo 'school_isolation_test: OK'
