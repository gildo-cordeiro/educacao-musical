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

create function pg_temp.lesson(p_teacher text, p_date date) returns bigint
language sql as $$
  select l.id from lessons l join teachers t on t.id = l.teacher_id where t.name = p_teacher and l.date = p_date;
$$;

-- Saved while logged in as the owner, because RLS hides other teachers' students from Ana.
create temp table student_ids as select id, name from students;
create function pg_temp.student(p_name text) returns bigint
language sql as $$ select id from student_ids where name = p_name $$;

-- Ana teaches a group (Bia, Caio) and Beto teaches Duda, every week on today's weekday.
do $$
declare
  v_ana bigint := (select id from teachers where name = 'Ana');
  v_beto bigint := (select id from teachers where name = 'Beto');
  v_start bigint := (select id from plans where name = 'Start');
  v_dow int := extract(dow from school_today());
  v_group bigint; v_solo bigint;
begin
  insert into slots (teacher_id, room_id, weekday, start_time, kind, capacity)
  values (v_ana, 1, v_dow, '14:00', 'group', 3) returning id into v_group;
  insert into slots (teacher_id, room_id, weekday, start_time) values (v_beto, 2, v_dow, '14:00') returning id into v_solo;
  perform test_save_enrollment(null, pg_temp.student('Bia'), 1, v_ana, v_start, 60, school_today() - 30, 10, 'active', array[v_group]);
  perform test_save_enrollment(null, pg_temp.student('Caio'), 1, v_ana, v_start, 60, school_today() - 30, 10, 'active', array[v_group]);
  perform test_save_enrollment(null, pg_temp.student('Duda'), 1, v_beto, v_start, 60, school_today() - 30, 10, 'active', array[v_solo]);
  update enrollments set created_at = now() - interval '30 days';
  for d in -14..7 by 7 loop
    perform test_generate_lessons(school_today() + d);
  end loop;
  insert into holidays (date) values (school_today() - 14);
  update lessons set status = 'cancelled' where date = school_today() - 7 and teacher_id = v_ana;
end $$;

create temp table beto_lesson as select pg_temp.lesson('Beto', school_today()) as id;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
declare
  v_today bigint := pg_temp.lesson('Ana', school_today());
  v_bia bigint := pg_temp.student('Bia');
  v_caio bigint := pg_temp.student('Caio');
  v_duda bigint := pg_temp.student('Duda');
  v_rows int;
begin
  -- Marking part of the class saves it, but the lesson isn't given until everyone is marked.
  perform save_lesson_record(v_today, '  Escalas maiores  ',
    jsonb_build_array(jsonb_build_object('student_id', v_bia, 'status', 'present', 'note', ' Ótima evolução ')));
  assert (select (status, report) = ('scheduled'::lesson_status, 'Escalas maiores') from lessons where id = v_today),
    'the report is saved trimmed and the lesson is not given yet';
  assert (select (status, note) = ('present'::attendance_status, 'Ótima evolução')
            from attendance where lesson_id = v_today and student_id = v_bia), 'attendance and note are saved';

  perform save_lesson_record(v_today, 'Escalas maiores. Tarefa: arpejos', jsonb_build_array(
    jsonb_build_object('student_id', v_bia, 'status', 'present', 'note', 'Ótima evolução'),
    jsonb_build_object('student_id', v_caio, 'status', 'absent_makeup', 'note', '')));
  assert (select status from lessons where id = v_today) = 'held', 'with everyone marked the lesson is given';
  assert (select (status, note) is not distinct from ('absent_makeup'::attendance_status, null::text)
            from attendance where lesson_id = v_today and student_id = v_caio), 'an empty note is stored as null';

  perform save_lesson_record(v_today, '', '[]');
  assert (select report from lessons where id = v_today) is null, 'clearing the report stores null';

  -- Clearing a mark puts the lesson back to scheduled.
  perform save_lesson_record(v_today, null, jsonb_build_array(jsonb_build_object('student_id', v_caio, 'status', null)));
  assert (select status from lessons where id = v_today) = 'scheduled', 'an unmarked student means the lesson is not given';

  -- Only the lesson's own students, only from its day on, never on a cancelled lesson or a holiday.
  perform pg_temp.expect_error(format(
    $q$select save_lesson_record(%s, null, '[{"student_id": %s, "status": "present"}]')$q$, v_today, v_duda),
    'Esse aluno não está nesta aula.');
  perform pg_temp.expect_error(format(
    $q$insert into attendance (lesson_id, student_id, status) values (%s, %s, 'present')$q$, v_today, v_duda),
    '%row-level security%');
  perform pg_temp.expect_error(format(
    'update attendance set student_id = %s where lesson_id = %s and student_id = %s', v_duda, v_today, v_bia),
    'Só o dono pode mudar os alunos%');
  perform pg_temp.expect_error(format(
    $q$select save_lesson_record(%s, null, '[{"student_id": %s, "status": "present"}]')$q$,
    pg_temp.lesson('Ana', school_today() + 7), v_bia), 'A presença só pode ser marcada a partir do dia da aula.');
  perform pg_temp.expect_error(format(
    $q$select save_lesson_record(%s, null, '[{"student_id": %s, "status": "absent"}]')$q$,
    pg_temp.lesson('Ana', school_today() - 7), v_bia), 'Esta aula foi cancelada%');
  perform pg_temp.expect_error(format(
    $q$select save_lesson_record(%s, null, '[{"student_id": %s, "status": "absent"}]')$q$,
    pg_temp.lesson('Ana', school_today() - 14), v_bia), 'Este dia é feriado%');

  -- A report can be written ahead (a plan for the lesson), without attendance; a note needs a mark.
  perform save_lesson_record(pg_temp.lesson('Ana', school_today() + 7), 'Trazer a partitura',
    jsonb_build_array(jsonb_build_object('student_id', v_bia, 'status', null, 'note', 'Afinar o violão')));
  assert (select note from attendance where lesson_id = pg_temp.lesson('Ana', school_today() + 7) and student_id = v_bia)
    is null, 'a note without a mark is not saved';
  assert (select status from lessons where id = pg_temp.lesson('Ana', school_today() + 7)) = 'scheduled',
    'a report alone does not make the lesson given';

  -- Other teachers' lessons are invisible.
  assert pg_temp.lesson('Beto', school_today()) is null, 'Ana does not see Beto''s lesson';
  perform pg_temp.expect_error(format('select save_lesson_record(%s, ''x'', ''[]'')', (select id from beto_lesson)),
    'Aula não encontrada.');
  update attendance set status = 'present'
   where lesson_id not in (select id from lessons where teacher_id = my_teacher_id());
  get diagnostics v_rows = row_count;
  assert v_rows = 0, 'a teacher cannot mark other teachers'' students';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v_beto bigint := pg_temp.lesson('Beto', school_today());
begin
  assert (select report from lessons where id = pg_temp.lesson('Ana', school_today() + 7)) = 'Trazer a partitura',
    'the owner reads every report';
  perform save_lesson_record(v_beto, 'Aula dada pelo dono',
    jsonb_build_array(jsonb_build_object('student_id', pg_temp.student('Duda'), 'status', 'absent')));
  assert (select status from lessons where id = v_beto) = 'held', 'the owner can record any lesson';

  -- A lesson left with no students (kept by a report written ahead) is never given.
  delete from attendance where lesson_id = v_beto;
  perform save_lesson_record(v_beto, 'Sem alunos', '[]');
  assert (select status from lessons where id = v_beto) = 'scheduled', 'a lesson with no students is not given';
end $$;

\echo 'attendance_test: OK'
