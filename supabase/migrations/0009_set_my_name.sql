-- Profiles have no update policy for teachers, and one would also let them change their role,
-- so changing your own name goes through this function.
create or replace function set_my_name(p_name text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Entre no app para mudar seu nome.';
  end if;
  if coalesce(trim(p_name), '') = '' then
    raise exception 'Informe seu nome.';
  end if;
  if length(trim(p_name)) > 60 then
    raise exception 'Use no máximo 60 letras no nome.';
  end if;
  update profiles set name = trim(p_name) where id = auth.uid();
end $$;

revoke execute on function set_my_name(text) from public, anon;
grant execute on function set_my_name(text) to authenticated;
