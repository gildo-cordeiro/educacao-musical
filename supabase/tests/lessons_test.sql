\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, profile_id) values
  ('Ana', '00000000-0000-0000-0000-000000000002'), ('Beto', null);
insert into students (name) values ('Bia'), ('Caio'), ('Duda'), ('Eva');

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

create function pg_temp.expect_error(p_sql text, p_message text) returns void
language plpgsql as $$
begin
  execute p_sql;
  raise exception 'expected to fail: %', p_sql;
exception when others then
  if sqlerrm not like p_message then
    raise exception 'wrong error for %: %', p_sql, sqlerrm;
  end if;
end $$;

create function pg_temp.lesson(p_teacher text, p_date date, p_time time) returns bigint
language sql as $$
  select l.id from lessons l join teachers t on t.id = l.teacher_id
   where t.name = p_teacher and l.date = p_date and l.start_time = p_time;
$$;

create function pg_temp.roster(p_lesson bigint) returns text[]
language sql as $$
  select coalesce(array_agg(s.name order by s.name), '{}')
    from attendance a join students s on s.id = a.student_id where a.lesson_id = p_lesson;
$$;

do $$
declare
  v_next date := school_today() + 7;
  v_past date := school_today() - 7;
  v_dow int := extract(dow from v_next);
  v_ana bigint := (select id from teachers where name = 'Ana');
  v_beto bigint := (select id from teachers where name = 'Beto');
  v_start bigint := (select id from plans where name = 'Start');
  v_solo bigint; v_group bigint; v_beto_slot bigint; v_bia bigint; v_caio bigint; v_eva bigint; v_lesson bigint;
begin
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_ana, 1, v_dow, '14:00') returning id into v_solo;
  insert into slots (teacher_id, room_id, weekday, start_time, kind, capacity)
  values (v_ana, 2, v_dow, '18:00', 'group', 3) returning id into v_group;
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_beto, 3, v_dow, '14:00') returning id into v_beto_slot;
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_ana, 1, v_dow, '16:00');

  v_bia := test_save_enrollment(null, (select id from students where name = 'Bia'), 1, v_ana, v_start, 60,
                           school_today() - 30, 10, 'active', array[v_solo]);
  v_caio := test_save_enrollment(null, (select id from students where name = 'Caio'), 1, v_ana, v_start, 60,
                            school_today() - 30, 10, 'active', array[v_group]);
  perform test_save_enrollment(null, (select id from students where name = 'Duda'), 1, v_beto, v_start, 60,
                          school_today() - 30, 10, 'active', array[v_beto_slot]);

  assert test_generate_lessons(v_next) = 3, 'one lesson per slot with students; the empty slot has none';
  assert test_generate_lessons(v_next) = 0, 'opening the day again creates nothing new';
  v_lesson := pg_temp.lesson('Ana', v_next, '14:00');
  assert (select (room_id, duration_min, status) = (1, 60::smallint, 'scheduled'::lesson_status)
            from lessons where id = v_lesson), 'the lesson copies the slot';
  assert pg_temp.roster(v_lesson) = '{Bia}', 'the students come from the slot';
  assert (select status from attendance where lesson_id = v_lesson) is null, 'attendance starts unmarked';
  assert test_generate_lessons(v_next + 1) = 0, 'no lessons on another weekday';

  -- Upcoming lessons follow the enrollments.
  v_eva := test_save_enrollment(null, (select id from students where name = 'Eva'), 1, v_ana, v_start, 60,
                           school_today() - 30, 10, 'active', array[v_group]);
  perform test_generate_lessons(v_next);
  assert pg_temp.roster(pg_temp.lesson('Ana', v_next, '18:00')) = '{Caio,Eva}', 'a new student joins upcoming lessons';
  update enrollments set status = 'ended' where id = v_eva;
  perform test_generate_lessons(v_next);
  assert pg_temp.roster(pg_temp.lesson('Ana', v_next, '18:00')) = '{Caio}', 'a student who left is taken out';
  update enrollments set status = 'ended' where id = v_caio;
  perform test_generate_lessons(v_next);
  assert pg_temp.lesson('Ana', v_next, '18:00') is null, 'a lesson left without students is removed';

  -- No lessons before an enrollment was registered; past days keep the students they had.
  assert test_generate_lessons(v_past) = 0, 'enrollments registered today have no lessons last week';
  update enrollments set created_at = now() - interval '30 days';
  update enrollments set status = 'active' where id = v_caio;
  perform test_generate_lessons(v_past);
  v_lesson := pg_temp.lesson('Ana', v_past, '18:00');
  assert pg_temp.roster(v_lesson) = '{Caio}', 'a back-dated enrollment shows up on past days';
  update enrollments set status = 'ended' where id = v_caio;
  perform test_generate_lessons(v_past);
  assert pg_temp.roster(v_lesson) = '{Caio}', 'a past lesson keeps its students';

  -- Moving a slot's untouched upcoming lessons is the API's job (LessonControllerTest); here the move is emulated.
  update slots set start_time = '15:00' where id = v_solo;
  delete from lessons where slot_id = v_solo and date >= v_next;
  assert pg_temp.lesson('Ana', v_past, '14:00') is not null, 'the past lesson keeps its time';
  perform test_generate_lessons(v_next);
  v_lesson := pg_temp.lesson('Ana', v_next, '15:00');
  assert v_lesson is not null, 'the lesson comes back at the new time';

  -- Marked attendance is history: the lesson stays even after the student leaves.
  -- Attendance is only marked from the lesson's day on (0015), so mark this upcoming one as the system.
  perform set_config('request.jwt.claim.sub', '', false);
  reset role;
  update attendance set status = 'present' where lesson_id = v_lesson;
  set role authenticated;
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);
  update enrollments set status = 'ended' where id = v_bia;
  perform test_generate_lessons(v_next);
  assert pg_temp.roster(v_lesson) = '{Bia}', 'marked attendance is kept';

  -- The owner cancels and restores lessons; a cancelled lesson is left alone.
  v_lesson := pg_temp.lesson('Beto', v_next, '14:00');
  update lessons set status = 'cancelled' where id = v_lesson;
  update lessons set status = 'scheduled' where id = v_lesson;

  insert into holidays (date, name) values (v_next, 'Feriado municipal');
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_next date := school_today() + 7;
  v_lesson bigint := pg_temp.lesson('Ana', v_next, '15:00');
  v_rows int;
begin
  perform test_generate_lessons(v_next);
  assert (select count(*) from lessons where date = v_next) = 1, 'a teacher sees only their own lessons';
  assert (select count(*) from attendance where lesson_id = v_lesson) = 1, 'a teacher sees who is in their lessons';
  assert (select name from holidays where date = v_next) = 'Feriado municipal', 'everyone sees holidays';

  update lessons set report = 'Escalas maiores' where id = v_lesson;
  assert (select report from lessons where id = v_lesson) = 'Escalas maiores', 'a teacher writes in their lesson';
  perform pg_temp.expect_error(format('update lessons set status = ''cancelled'' where id = %s', v_lesson),
    'O administrador não liberou%');
  perform pg_temp.expect_error(format('update lessons set start_time = ''08:00'' where id = %s', v_lesson),
    'Só o dono pode mudar%');
  perform pg_temp.expect_error(format('update lessons set moved_from_id = %s where id = %s', v_lesson, v_lesson),
    'Só o dono pode mudar%');
  perform pg_temp.expect_error(format(
    $q$insert into lessons (date, teacher_id, room_id, start_time) values (%L, %s, 1, '08:00')$q$,
    v_next, (select id from teachers where name = 'Ana')), '%row-level security%');
  perform pg_temp.expect_error($q$insert into holidays (date) values ('2026-12-25')$q$, '%row-level security%');

  delete from lessons where id = v_lesson;
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher cannot delete lessons';
  update lessons set report = 'x' where teacher_id <> (select id from teachers where name = 'Ana');
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher cannot touch other teachers'' lessons';
end $$;

\echo 'lessons_test: OK'
