do $$
begin
  if exists (select 1
               from (select user_id, school_id from school_members
                     union
                     select t.profile_id, t.school_id from teachers t join profiles p on p.id = t.profile_id
                      where p.role = 'owner') r
              group by user_id having count(distinct school_id) > 1) then
    raise exception 'Há logins em mais de uma escola: cada login pertence a uma escola só (ADR 0041).';
  end if;
end $$;

alter table school_members rename to user_roles;
alter table user_roles rename constraint school_members_school_id_fkey to user_roles_school_id_fkey;
alter table user_roles rename constraint school_members_user_id_fkey to user_roles_user_id_fkey;
alter table user_roles drop constraint school_members_pkey;
alter table user_roles add constraint user_roles_pkey primary key (school_id, user_id, role);
alter table user_roles add column left_at timestamptz;
alter index school_members_user rename to user_roles_user;
alter policy read_own_memberships on user_roles rename to read_own_roles;

insert into user_roles (school_id, user_id, role)
select t.school_id, t.profile_id, 'teacher'
  from teachers t join profiles p on p.id = t.profile_id
 where p.role = 'owner'
on conflict do nothing;

create or replace function current_school_id() returns bigint
language sql stable security definer set search_path = public as $$
  select min(school_id) from user_roles where user_id = auth.uid() and left_at is null;
$$;

create or replace function set_school_id() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_school bigint;
begin
  if tg_op = 'UPDATE' then
    if new.school_id is distinct from old.school_id then
      raise exception 'Um cadastro não pode mudar de escola.';
    end if;
    return new;
  end if;
  if tg_nargs = 2 then
    execute format('select school_id from %I where id = $1', tg_argv[0])
      into v_school using (to_jsonb(new) ->> tg_argv[1])::bigint;
  elsif auth.uid() is not null then
    v_school := current_school_id();
    if v_school is null then
      raise exception 'Seu login não está ligado a uma escola.';
    end if;
  else
    v_school := coalesce(new.school_id, only_school_id());
  end if;
  new.school_id := v_school;
  return new;
end $$;

drop policy member_read_school on schools;
create policy member_read_school on schools for select to authenticated
  using (id = current_school_id());

create or replace function check_user_role_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from user_roles where user_id = new.user_id and school_id <> new.school_id) then
    raise exception 'Este login já pertence a outra escola. Use outro login para esta escola.';
  end if;
  return new;
end $$;

create trigger check_user_role_school before insert or update of school_id, user_id on user_roles
  for each row execute function check_user_role_school();

create or replace function keep_school_admin() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.role = 'owner' and old.left_at is null
     and exists (select 1 from schools where id = old.school_id)
     and not exists (select 1 from user_roles where school_id = old.school_id and role = 'owner' and left_at is null) then
    raise exception 'A escola precisa de pelo menos um administrador.';
  end if;
  return null;
end $$;

create trigger keep_school_admin after update or delete on user_roles
  for each row execute function keep_school_admin();

revoke execute on function check_user_role_school() from public, anon, authenticated;
revoke execute on function keep_school_admin() from public, anon, authenticated;

create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_role user_role;
begin
  insert into profiles (id, name, role)
  values (new.id,
          coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1)),
          case when exists (select 1 from profiles where role = 'owner')
               then 'teacher'::user_role else 'owner'::user_role end)
  returning role into v_role;
  insert into user_roles (school_id, user_id, role)
  select only_school_id(), new.id, v_role
   where only_school_id() is not null;
  return new;
end $$;

create or replace function sync_member_role() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_school bigint;
begin
  select min(school_id) into v_school from user_roles where user_id = new.id;
  if v_school is null then
    return new;
  end if;
  insert into user_roles (school_id, user_id, role) values (v_school, new.id, new.role)
  on conflict (school_id, user_id, role) do update set left_at = null;
  update user_roles set left_at = now()
   where user_id = new.id and role = old.role and left_at is null
     and not (old.role = 'teacher' and exists (select 1 from teachers where profile_id = new.id));
  return new;
end $$;

create or replace function join_teacher_school(p_teacher_id bigint, p_user uuid) returns void
language sql security definer set search_path = public as $$
  insert into user_roles (school_id, user_id, role)
  select t.school_id, p_user, 'teacher'
    from teachers t
   where t.id = p_teacher_id
  on conflict (school_id, user_id, role) do update set left_at = null;
$$;
