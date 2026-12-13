-- Tests only, loaded after the migrations: a login created by a test joins the only school, as its administrator
-- if it is the first one, so tests need not set up roles. Production logins join a school only by creating
-- one or by an invite (create_school_test.sql runs without this file).
create function test_new_login() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_role user_role := case when exists (select 1 from user_roles where role = 'owner') then 'teacher' else 'owner' end;
begin
  update profiles set role = v_role where id = new.id;
  insert into user_roles (school_id, user_id, role)
  select only_school_id(), new.id, v_role where only_school_id() is not null;
  return new;
end $$;

create trigger zz_test_new_login after insert on auth.users
  for each row execute function test_new_login();
