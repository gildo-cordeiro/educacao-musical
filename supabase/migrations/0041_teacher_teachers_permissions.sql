create or replace function teacher_directory()
returns table (id bigint, name text, phone text, active boolean, has_login boolean)
language sql stable security definer set search_path = public as $$
  select t.id, t.name, t.phone, t.active, t.profile_id is not null
    from teachers t
   where my_teacher_id() is not null
     and teacher_allowed('teachers_manage', false)
     and t.school_id = current_school_id()
   order by t.name;
$$;

create or replace function teacher_directory_instruments()
returns table (teacher_id bigint, instrument_id bigint, instrument_name text)
language sql stable security definer set search_path = public as $$
  select ti.teacher_id, i.id, i.name
    from teacher_instruments ti
    join instruments i on i.id = ti.instrument_id
    join teachers t on t.id = ti.teacher_id
   where my_teacher_id() is not null
     and teacher_allowed('teachers_manage', false)
     and t.school_id = current_school_id()
     and i.school_id = current_school_id()
   order by i.name;
$$;

create or replace function teacher_save(p_id bigint, p_name text, p_phone text, p_active boolean, p_instruments bigint[])
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_id bigint := p_id;
  v_wanted bigint[] := coalesce((select array_agg(distinct x) from unnest(p_instruments) x), '{}');
begin
  if my_teacher_id() is null or not teacher_allowed('teachers_manage', false) then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  if btrim(coalesce(p_name, '')) = '' or length(p_name) > 200 or length(coalesce(p_phone, '')) > 40 then
    raise exception 'Confira o nome e o telefone do professor.';
  end if;
  if (select count(*) from instruments where school_id = current_school_id() and id = any(v_wanted)) <> cardinality(v_wanted) then
    raise exception 'Escolha só instrumentos cadastrados na escola.';
  end if;
  if v_id is null then
    insert into teachers (name, phone, active, payout_percentage)
    values (p_name, p_phone, p_active, (select default_payout_percentage from schools where id = current_school_id()))
    returning id into v_id;
  else
    update teachers set name = p_name, phone = p_phone, active = p_active
     where id = v_id and school_id = current_school_id();
    if not found then
      raise exception 'Professor não encontrado.';
    end if;
  end if;
  delete from teacher_instruments where teacher_id = v_id;
  insert into teacher_instruments (teacher_id, instrument_id) select v_id, unnest(v_wanted);
  return v_id;
end $$;

create or replace function teacher_remove(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if my_teacher_id() is null or not teacher_allowed('teachers_manage', false) then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  if p_id = my_teacher_id() then
    raise exception 'Você não pode excluir o seu próprio cadastro.';
  end if;
  delete from teachers where id = p_id and school_id = current_school_id();
  if not found then
    raise exception 'Professor não encontrado.';
  end if;
end $$;

revoke execute on function teacher_directory(), teacher_directory_instruments(), teacher_save(bigint, text, text, boolean, bigint[]),
  teacher_remove(bigint) from public, anon;
grant execute on function teacher_directory(), teacher_directory_instruments(), teacher_save(bigint, text, text, boolean, bigint[]),
  teacher_remove(bigint) to authenticated;
