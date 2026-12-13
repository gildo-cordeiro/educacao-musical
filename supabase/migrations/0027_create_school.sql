create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, name, role)
  values (new.id,
          coalesce(nullif(btrim(new.raw_user_meta_data->>'name'), ''), split_part(new.email, '@', 1)),
          'teacher');
  return new;
end $$;

create unique index schools_tax_id_unique on schools (tax_id) where tax_id is not null;

create or replace function create_school(p_name text, p_tax_id text) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_school bigint;
begin
  if auth.uid() is null then
    raise exception 'Entre no app para criar a escola.';
  end if;
  if exists (select 1 from user_roles where user_id = auth.uid()) then
    raise exception 'Seu login já pertence a uma escola.';
  end if;
  if exists (select 1 from schools where tax_id = p_tax_id) then
    raise exception 'Já existe uma escola com este CNPJ.';
  end if;
  insert into schools (name, tax_id) values (btrim(p_name), p_tax_id) returning id into v_school;
  insert into user_roles (school_id, user_id, role) values (v_school, auth.uid(), 'owner');
  update profiles set role = 'owner' where id = auth.uid();
  return v_school;
end $$;

revoke execute on function create_school(text, text) from public, anon;
grant execute on function create_school(text, text) to authenticated;
