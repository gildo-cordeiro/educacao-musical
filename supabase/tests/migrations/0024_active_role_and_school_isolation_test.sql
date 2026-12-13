\set ON_ERROR_STOP 1

insert into daily_summary_runs values (current_date - 1), (current_date);

\ir ../../migrations/0024_active_role_and_school_isolation.sql

do $$
begin
  assert (select count(*) from daily_summary_runs where school_id = (select id from schools)) = 2,
    'past daily summaries belong to the only school';
end $$;

\echo '0024_active_role_and_school_isolation_test: OK'
