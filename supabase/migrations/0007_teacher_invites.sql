-- Owner invites a teacher from the app (issue #34, ADR 0015). The invite-teacher Edge Function calls
-- check_teacher_invite with the owner's token before it creates the login, then link_teacher_login.
create or replace function check_teacher_invite(p_teacher_id bigint, p_email text)
returns table (teacher_name text, current_profile_id uuid)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_owner() then
    raise exception 'Só o dono pode convidar professores';
  end if;
  if not exists (select 1 from teachers where id = p_teacher_id) then
    raise exception 'Professor não encontrado';
  end if;
  if exists (select 1 from teachers t join auth.users u on u.id = t.profile_id
             where lower(u.email) = lower(trim(p_email)) and t.id <> p_teacher_id) then
    raise exception 'O e-mail % já está ligado a outro professor.', trim(p_email);
  end if;
  return query select t.name, t.profile_id from teachers t where t.id = p_teacher_id;
end $$;

-- invite_pending: the teacher has not opened the invite and set a password yet.
drop function teacher_emails();
create function teacher_emails()
returns table (teacher_id bigint, email text, invite_pending boolean)
language sql stable security definer set search_path = public as $$
  select t.id, u.email::text, u.email_confirmed_at is null
  from teachers t join auth.users u on u.id = t.profile_id
  where is_owner();
$$;
