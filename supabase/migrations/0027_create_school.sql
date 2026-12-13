alter table schools rename column tax_id to cnpj;

create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, name, role)
  values (new.id,
          coalesce(nullif(btrim(new.raw_user_meta_data->>'name'), ''), split_part(new.email, '@', 1)),
          'teacher');
  return new;
end $$;

create unique index schools_cnpj_unique on schools (cnpj) where cnpj is not null;

create or replace function create_school(p_name text, p_cnpj text) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_school bigint;
begin
  insert into schools (name, cnpj) values (p_name, p_cnpj) returning id into v_school;
  insert into user_roles (school_id, user_id, role) values (v_school, auth.uid(), 'owner');
  update profiles set role = 'owner' where id = auth.uid();
  return v_school;
end $$;

revoke execute on function create_school(text, text) from public, anon;
grant execute on function create_school(text, text) to authenticated;
