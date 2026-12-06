-- Teachers must not see each other's Pix key or payout percentage.
drop policy teacher_read_teachers on teachers;
create policy teacher_read_self on teachers for select to authenticated using (id = my_teacher_id());

-- One transaction, so a bad e-mail doesn't leave a half-saved teacher behind.
create or replace function save_teacher(
  p_id bigint,
  p_name text,
  p_phone text,
  p_pix_key text,
  p_payout_percentage numeric,
  p_active boolean,
  p_instrument_ids bigint[],
  p_email text
) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_id bigint := p_id;
  v_user uuid;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode cadastrar professores';
  end if;

  if nullif(trim(p_email), '') is not null then
    select id into v_user from auth.users where lower(email) = lower(trim(p_email));
    if v_user is null then
      raise exception 'Nenhum login com o e-mail %. Crie o login no Supabase primeiro.', trim(p_email);
    end if;
    if exists (select 1 from teachers where profile_id = v_user and id is distinct from v_id) then
      raise exception 'O e-mail % já está ligado a outro professor.', trim(p_email);
    end if;
  end if;

  if v_id is null then
    insert into teachers (name, phone, pix_key, payout_percentage, active)
    values (p_name, p_phone, p_pix_key, p_payout_percentage, p_active)
    returning id into v_id;
  else
    update teachers
       set name = p_name, phone = p_phone, pix_key = p_pix_key,
           payout_percentage = p_payout_percentage, active = p_active
     where id = v_id;
  end if;

  delete from teacher_instruments where teacher_id = v_id;
  insert into teacher_instruments (teacher_id, instrument_id)
  select v_id, unnest(coalesce(p_instrument_ids, '{}'));

  if v_user is not null then
    update teachers set profile_id = v_user where id = v_id;
    update profiles set role = 'teacher' where id = v_user and role <> 'owner';
  end if;

  return v_id;
end $$;
