\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'dono-a@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null);

insert into schools (name) values ('Outra Escola');

insert into auth.users values
  ('00000000-0000-0000-0000-000000000003', 'dono-b@test', null),
  ('00000000-0000-0000-0000-000000000004', 'sem-escola@test', null);

create temp table ids as select
  (select id from schools where name = 'Educação Musical') as a,
  (select id from schools where name = 'Outra Escola') as b;
grant select on ids to authenticated;

create function pg_temp.error_of(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlerrm;
end $$;

do $$
declare
  v ids := (select ids from ids);
begin
  assert (select array_agg(school_id) from school_members where user_id = '00000000-0000-0000-0000-000000000002') = array[v.a],
    'with one school, a new login joins it';
  assert not exists (select 1 from school_members where user_id in
                     ('00000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000004')),
    'with more than one school, a new login joins none until linked';

  update profiles set role = 'owner' where id = '00000000-0000-0000-0000-000000000003';
  insert into school_members values (v.b, '00000000-0000-0000-0000-000000000003', 'owner');

  update schools set tax_id = '12.345.678/0001-90' where id = v.b;
  update schools set tax_id = '123.456.789-09' where id = v.b;
  assert pg_temp.error_of(format('update schools set tax_id = ''123'' where id = %s', v.b)) like '%schools_tax_id_valid%',
    'a school''s document is a CPF or a CNPJ';
  assert pg_temp.error_of('insert into rooms (name) values (''Sala sem escola'')') like '%school_id%',
    'without a login and with two schools, a row needs its school';
  insert into teachers (name, school_id) values ('Beto', v.b);
  assert (select school_id from teachers where name = 'Beto') = v.b, 'without a login the given school is kept';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v ids := (select ids from ids);
begin
  assert current_school_id() = v.a, 'the owner of A is in A';
  execute format('insert into rooms (name, school_id) values (''Sala A'', %s)', v.b);
  assert (select school_id from rooms where name = 'Sala A') = v.a, 'the school comes from the login, not from the app';
  assert pg_temp.error_of(format('update rooms set school_id = %s where name = ''Sala A''', v.b))
    = 'Um cadastro não pode mudar de escola.', 'a row never moves to another school';
  insert into holidays (date, name) values ('2026-12-25', 'Natal');
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';

do $$
declare
  v ids := (select ids from ids);
  v_teacher bigint;
  v_student bigint;
  v_enrollment bigint;
begin
  assert current_school_id() = v.b, 'the owner of B is in B';
  insert into rooms (name) values ('Sala 1');
  assert (select count(*) from rooms where lower(name) = 'sala 1') = 2, 'room names are unique per school, not overall';
  assert pg_temp.error_of('insert into rooms (name) values (''sala 1 '')') like '%rooms_name_unique%',
    'room names are still unique within a school';
  insert into holidays (date, name) values ('2026-12-25', 'Natal');
  assert (select count(*) from holidays where date = '2026-12-25') = 2, 'each school marks its own holidays';

  insert into instruments (name) values ('Flauta');
  insert into plans (name, classes_per_week, drums_price, standard_price) values ('Mensal', 1, 100, 100);
  v_teacher := save_teacher(null, 'Carla', null, null, 50, true,
    array[(select id from instruments where name = 'Flauta')], null);
  insert into students (name) values ('Duda') returning id into v_student;
  insert into slots (teacher_id, room_id, weekday, start_time)
  values (v_teacher, (select id from rooms where name = 'Sala 1' and school_id = v.b), 1, '10:00');
  v_enrollment := save_enrollment(null, v_student, (select id from instruments where name = 'Flauta'), v_teacher,
    (select id from plans where name = 'Mensal'), 100, school_today() - 14, 10, 'active',
    array(select id from slots where teacher_id = v_teacher));
  perform generate_lessons(school_today() + (8 - extract(isodow from school_today())::int));
  update invoices set status = 'paid', paid_on = current_date, payment_method = 'pix' where enrollment_id = v_enrollment;

  assert (select school_id from teachers where id = v_teacher) = v.b
     and (select bool_and(school_id = v.b) from teacher_instruments where teacher_id = v_teacher)
     and (select school_id from students where id = v_student) = v.b
     and (select school_id from enrollments where id = v_enrollment) = v.b
     and (select bool_and(school_id = v.b) from enrollment_slots where enrollment_id = v_enrollment)
     and (select bool_and(school_id = v.b) from invoices where enrollment_id = v_enrollment),
    'everything the owner of B saves is in B';
  assert (select count(*) from lessons where teacher_id = v_teacher) = 1
     and (select bool_and(school_id = v.b) from lessons where teacher_id = v_teacher)
     and (select bool_and(a.school_id = v.b) from attendance a join lessons l on l.id = a.lesson_id where l.teacher_id = v_teacher),
    'lessons and attendance take their teacher''s school';
  assert (select count(*) from payouts where teacher_id = v_teacher) = 1
     and (select bool_and(school_id = v.b) from payouts where teacher_id = v_teacher),
    'payouts take their invoice''s school';
end $$;

reset role;

do $$
declare
  v ids := (select ids from ids);
begin
  perform link_teacher_login((select id from teachers where name = 'Carla'), 'sem-escola@test');
  assert (select array_agg(school_id) from school_members where user_id = '00000000-0000-0000-0000-000000000004') = array[v.b],
    'linking a login to a teacher joins the teacher''s school';
  perform save_teacher((select id from teachers where name = 'Beto'), 'Beto', null, null, 50, true, null, 'ana@test');
  assert (select count(*) from school_members where user_id = '00000000-0000-0000-0000-000000000002') = 2,
    'saving a teacher with a login joins that school too';
  update profiles set role = 'owner' where id = '00000000-0000-0000-0000-000000000004';
  assert (select role from school_members where user_id = '00000000-0000-0000-0000-000000000004') = 'owner',
    'the role follows profiles.role';
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert current_school_id() is null, 'a login in two schools has no current school yet';
  assert pg_temp.error_of('insert into rooms (name) values (''Sala 7'')') = 'Seu login está em mais de uma escola: escolha a escola antes de salvar.',
    'and cannot save until it has one';
  assert (select count(*) from schools) = 2, 'a member reads each of their schools';
end $$;

reset role;
delete from school_members where user_id = '00000000-0000-0000-0000-000000000004';
set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000004';

do $$
begin
  assert pg_temp.error_of('insert into rooms (name) values (''Sala 8'')') = 'Seu login não está ligado a uma escola.',
    'a login in no school cannot save';
end $$;

\echo 'schools_test: OK'
