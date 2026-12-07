-- The school's owner (Gildo's brother-in-law) becomes an owner too; Gildo stays one to look into problems.
-- His login is created in the Supabase dashboard with his phone, so the trigger makes him a teacher.
-- The phone has 8 digits after the area code; the login may have been created with a leading 9.
do $$
begin
  update profiles p set role = 'owner'
    from auth.users u
   where u.id = p.id and u.email in ('558491662858@tel.invalid', '5584991662858@tel.invalid');
  -- A database without logins is a test database, where this has nothing to do.
  if not found and exists (select 1 from profiles) then
    raise exception 'Login of the school owner (84 9166-2858) not found: create it in Authentication > Users first';
  end if;
end $$;
