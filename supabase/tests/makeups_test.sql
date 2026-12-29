\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);
insert into teachers (name, profile_id) values
  ('Ana', '00000000-0000-0000-0000-000000000002'), ('Beto', null);
insert into students (name) values ('Bia'), ('Caio'), ('Duda');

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

create temp table ids as
  select 'student:' || name as key, id from students
  union all select 'teacher:' || name, id from teachers;
create function pg_temp.id(p_key text) returns bigint language sql as $$ select id from ids where key = p_key $$;

create function pg_temp.slot_lesson(p_teacher text, p_date date) returns bigint
language sql as $$
  select id from lessons where teacher_id = pg_temp.id('teacher:' || p_teacher) and date = p_date and slot_id is not null;
$$;

create function pg_temp.makeups_of(p_lesson bigint) returns setof lessons
language sql as $$ select * from lessons where makeup_for_id = p_lesson and status <> 'cancelled' $$;

-- Ana teaches a group (Bia, Caio) in room 1 and Beto teaches Duda in room 2, at 14:00 on today's weekday.
-- Beto also uses room 1 at 10:00 three days from now.
do $$
declare
  v_start bigint := (select id from plans where name = 'Start');
  v_dow int := extract(dow from school_today());
  v_group bigint; v_solo bigint; v_extra bigint;
begin
  insert into slots (teacher_id, room_id, weekday, start_time, kind, capacity)
  values (pg_temp.id('teacher:Ana'), 1, v_dow, '14:00', 'group', 3) returning id into v_group;
  insert into slots (teacher_id, room_id, weekday, start_time)
  values (pg_temp.id('teacher:Beto'), 2, v_dow, '14:00') returning id into v_solo;
  insert into slots (teacher_id, room_id, weekday, start_time)
  values (pg_temp.id('teacher:Beto'), 1, extract(dow from school_today() + 3), '10:00') returning id into v_extra;
  perform test_save_enrollment(null, pg_temp.id('student:Bia'), 1, pg_temp.id('teacher:Ana'), v_start, 60,
                          school_today() - 30, 10, 'active', array[v_group]);
  perform test_save_enrollment(null, pg_temp.id('student:Caio'), 1, pg_temp.id('teacher:Ana'), v_start, 60,
                          school_today() - 30, 10, 'active', array[v_group]);
  perform test_save_enrollment(null, pg_temp.id('student:Duda'), 1, pg_temp.id('teacher:Beto'),
                          (select id from plans where name = 'Comfort'), 60,
                          school_today() - 30, 10, 'active', array[v_solo, v_extra]);
  update enrollments set created_at = now() - interval '30 days';
  perform test_generate_lessons(school_today() - 7);
  perform test_generate_lessons(school_today());
  insert into holidays (date) values (school_today() + 2);
  perform save_lesson_record(pg_temp.slot_lesson('Beto', school_today()), null,
    jsonb_build_array(jsonb_build_object('student_id', pg_temp.id('student:Duda'), 'status', 'absent_makeup')));
end $$;

-- Saved while logged in as the owner, because RLS hides Beto's lessons from Ana.
insert into ids select 'lesson:Beto', pg_temp.slot_lesson('Beto', school_today());

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_missed bigint := pg_temp.slot_lesson('Ana', school_today() - 7);
  v_bia bigint := pg_temp.id('student:Bia');
  v_caio bigint := pg_temp.id('student:Caio');
  v_makeup lessons;
  v_id bigint;
begin
  perform save_lesson_record(v_missed, 'Escalas', jsonb_build_array(
    jsonb_build_object('student_id', v_bia, 'status', 'present'),
    jsonb_build_object('student_id', v_caio, 'status', 'absent_makeup')));

  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 1)', v_missed, v_bia, school_today() + 1, '14:00'),
    'Só uma falta com reposição pode ter reposição agendada.');
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 2)', v_missed, v_caio, school_today() + 7, '14:30'),
    'O professor já tem aula nesse horário.');
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 1)', v_missed, v_caio, school_today() + 3, '10:30'),
    'A sala já está ocupada nesse horário.');
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 3)', v_missed, v_caio, school_today() - 1, '10:00'),
    'A reposição não pode ser numa data passada.');
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 999)', v_missed, v_caio, school_today() + 1, '10:00'),
    'Sala não encontrada.');
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 1)', v_missed, v_caio, school_today() + 2, '10:00'),
    'Este dia é feriado%');
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 1)',
    (select max(id) from lessons) + 100, v_caio, school_today() + 1, '10:00'),
    'Aula não encontrada.');

  v_id := schedule_makeup(v_missed, v_caio, school_today() + 1, '14:00', 2);
  select * into v_makeup from lessons where id = v_id;
  assert (v_makeup.makeup_for_id, v_makeup.slot_id, v_makeup.teacher_id, v_makeup.status, v_makeup.duration_min)
         is not distinct from (v_missed, null::bigint, pg_temp.id('teacher:Ana'), 'scheduled'::lesson_status, 60::smallint),
    'the make-up is a lesson of the same teacher, linked to the missed one';
  assert (select array_agg(student_id) from attendance where lesson_id = v_id) = array[v_caio],
    'only the absent student is in the make-up';
  assert exists (select 1 from lessons l join attendance a on a.lesson_id = l.id
                  where l.date = school_today() + 1 and a.student_id = v_caio),
    'the make-up shows on the teacher''s day';

  perform test_generate_lessons(school_today() + 1);
  assert exists (select 1 from lessons where id = v_id), 'opening the day keeps the make-up';

  -- Scheduling again moves it; it never doubles.
  v_id := schedule_makeup(v_missed, v_caio, school_today() + 1, '15:00', 1);
  assert (select count(*) from pg_temp.makeups_of(v_missed)) = 1, 'one make-up per absence';
  assert (select (start_time, room_id) = ('15:00'::time, 1::bigint) from lessons where id = v_id), 'the make-up moved';

  perform pg_temp.expect_error(format('update attendance set status = ''absent'' where lesson_id = %s and student_id = %s',
    v_missed, v_caio), 'Esta falta já tem reposição agendada%');

  perform unschedule_makeup(v_missed, v_caio);
  assert not exists (select 1 from pg_temp.makeups_of(v_missed)), 'the make-up was undone';
  perform pg_temp.expect_error(format('select unschedule_makeup(%s, %s)', v_missed, v_caio),
    'Esta falta não tem reposição agendada.');

  -- Today's make-up gets attendance and a report like any lesson, and then can't be moved.
  v_id := schedule_makeup(v_missed, v_caio, school_today(), '16:00', 1);
  perform test_generate_lessons(school_today());
  perform save_lesson_record(v_id, 'Reposição: escalas',
    jsonb_build_array(jsonb_build_object('student_id', v_caio, 'status', 'present')));
  assert (select (status, report) = ('held'::lesson_status, 'Reposição: escalas') from lessons where id = v_id),
    'a make-up is given like a normal lesson';
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 1)', v_missed, v_caio, school_today() + 1, '10:00'),
    'Esta reposição já foi registrada%');
  perform pg_temp.expect_error(format('select unschedule_makeup(%s, %s)', v_missed, v_caio), 'Esta reposição já foi registrada%');

  -- Not on other teachers' lessons, and the helpers aren't callable.
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 1)',
    pg_temp.id('lesson:Beto'),
    pg_temp.id('student:Duda'), school_today() + 1, '10:00'), 'Aula não encontrada.');
  perform pg_temp.expect_error(format('select makeup_of(%s, %s)', v_missed, v_caio), '%permission denied%');
  perform pg_temp.expect_error($q$insert into lessons (date, teacher_id, room_id, start_time) values (current_date, 1, 1, '10:00')$q$,
    '%row-level security%');
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v_beto_lesson bigint := pg_temp.slot_lesson('Beto', school_today());
  v_duda bigint := pg_temp.id('student:Duda');
  v_id bigint;
begin
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 4)', v_beto_lesson, v_duda, school_today(), '14:30'),
    'A reposição tem que ser depois da aula perdida.');

  -- Not when the student has another lesson then, even with another teacher.
  insert into lessons (date, teacher_id, room_id, start_time)
  values (school_today() + 4, pg_temp.id('teacher:Ana'), 3, '10:00') returning id into v_id;
  insert into attendance (lesson_id, student_id) values (v_id, v_duda);
  perform pg_temp.expect_error(format('select schedule_makeup(%s, %s, %L, %L, 4)', v_beto_lesson, v_duda, school_today() + 4, '10:30'),
    'O aluno já tem aula nesse horário.');

  -- The owner can schedule any teacher's make-up; cancelling it frees the absence.
  v_id := schedule_makeup(v_beto_lesson, v_duda, school_today() + 1, '10:00', 2);
  assert (select teacher_id from lessons where id = v_id) = pg_temp.id('teacher:Beto'), 'the make-up keeps the teacher';
  update lessons set status = 'cancelled' where id = v_id;
  update attendance set status = 'absent' where lesson_id = v_beto_lesson and student_id = v_duda;
end $$;

\echo 'makeups_test: OK'
