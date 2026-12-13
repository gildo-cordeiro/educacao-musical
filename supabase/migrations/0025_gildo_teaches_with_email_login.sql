do $$
declare
  v_email_login uuid := '2e7db580-0199-44f7-ae0e-eb76a1afafaf';
  v_phone_login uuid := (select id from auth.users where email = '5584991044155@tel.invalid');
  v_teacher bigint := (select id from teachers where profile_id = v_phone_login and name = 'gildo');
begin
  if v_teacher is null or not exists (select 1 from profiles where id = v_email_login) then
    if exists (select 1 from profiles) and not exists (select 1 from teachers where profile_id = v_email_login) then
      raise exception 'Teacher "gildo" linked to the phone login (84) 99104-4155, or the e-mail login, not found';
    end if;
    return;
  end if;
  update user_roles set left_at = now() where user_id = v_phone_login and role = 'teacher' and left_at is null;
  update teachers set profile_id = v_email_login where id = v_teacher;
  perform join_teacher_school(v_teacher, v_email_login);
end $$;
