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
