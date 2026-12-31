drop trigger trg_guard_teacher_lead_update on leads;
drop function guard_teacher_lead_update();

drop policy teacher_update_leads on leads;

create policy teacher_update_leads on leads for update to authenticated
  using (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and ((select teacher_allowed('trial_result', true)) or (select teacher_allowed('leads_manage', false)))
  )
  with check (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and ((select teacher_allowed('trial_result', true)) or (select teacher_allowed('leads_manage', false)))
  );

create policy teacher_insert_leads on leads for insert to authenticated
  with check (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and (select teacher_allowed('leads_manage', false))
  );

create or replace function protect_lead_for_teachers() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if my_teacher_id() is null then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.status := 'scheduled';
    new.student_id := null;
    return new;
  end if;
  if old.status = 'enrolled' then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  if new.status is distinct from old.status then
    if new.status = 'enrolled' then
      if not teacher_allowed('leads_manage', false) then
        raise exception 'O administrador não liberou isso para o seu perfil.';
      end if;
    elsif not teacher_allowed('trial_result', true) then
      raise exception 'O administrador não liberou isso para o seu perfil.';
    end if;
  end if;
  if (to_jsonb(new) - 'status') is distinct from (to_jsonb(old) - 'status')
     and not teacher_allowed('leads_manage', false) then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  return new;
end $$;

create trigger protect_lead_for_teachers before insert or update on leads
  for each row execute function protect_lead_for_teachers();
