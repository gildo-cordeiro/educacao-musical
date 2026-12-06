\set ON_ERROR_STOP 1

insert into students (name) values ('Aluno teste');
insert into teachers (name) values ('Professor teste');

do $$
begin
  begin
    insert into enrollments (student_id, instrument_id, teacher_id, plan_id, monthly_fee, due_day)
    select s.id, 1, t.id, 1, 0, 10 from students s, teachers t where s.name = 'Aluno teste' and t.name = 'Professor teste';
    raise exception 'expected zero fee to fail';
  exception when check_violation then null;
  end;
end $$;

\echo 'enrollments_test: OK'
