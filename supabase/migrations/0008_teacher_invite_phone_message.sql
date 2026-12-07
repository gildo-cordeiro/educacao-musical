-- Teachers now log in with their phone (ADR 0015), so the login address is '<digits>@tel.invalid';
-- the owner must not see that address in an error.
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
    if p_email like '%@tel.invalid' then
      raise exception 'Esse celular já é o login de outro professor.';
    end if;
    raise exception 'O e-mail % já está ligado a outro professor.', trim(p_email);
  end if;
  return query select t.name, t.profile_id from teachers t where t.id = p_teacher_id;
end $$;
