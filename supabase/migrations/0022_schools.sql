create table schools (
  id         bigint generated always as identity primary key,
  name       text not null constraint schools_name_not_blank check (btrim(name) <> ''),
  tax_id     text constraint schools_tax_id_valid check (length(regexp_replace(tax_id, '\D', '', 'g')) in (11, 14)),
  city       text,
  phone      text,
  logo_url   text,
  color      text constraint schools_color_hex check (color ~ '^#[0-9A-Fa-f]{6}$'),
  created_at timestamptz not null default now()
);

create table school_members (
  school_id  bigint not null references schools(id) on delete cascade,
  user_id    uuid not null references profiles(id) on delete cascade,
  role       user_role not null,
  created_at timestamptz not null default now(),
  primary key (school_id, user_id)
);

create index school_members_user on school_members (user_id);

do $$
declare
  v_school bigint;
  t text;
begin
  insert into schools (name) values ('Educação Musical') returning id into v_school;
  foreach t in array array['instruments', 'rooms', 'plans', 'teachers', 'teacher_instruments', 'guardians',
    'students', 'leads', 'enrollments', 'slots', 'enrollment_slots', 'lessons', 'attendance', 'invoices',
    'payouts', 'holidays']
  loop
    execute format('alter table %I add column school_id bigint not null default %s references schools(id)', t, v_school);
    execute format('alter table %I alter column school_id drop default', t);
    if t <> 'holidays' then
      execute format('create index %I on %I (school_id)', t || '_school_id', t);
    end if;
  end loop;
  insert into school_members (school_id, user_id, role) select v_school, id, role from profiles;
end $$;

alter table holidays drop constraint holidays_pkey;
alter table holidays add constraint holidays_pkey primary key (school_id, date);

drop index instruments_name_unique;
drop index rooms_name_unique;
drop index plans_name_unique;
create unique index instruments_name_unique on instruments (school_id, lower(btrim(name)));
create unique index rooms_name_unique       on rooms       (school_id, lower(btrim(name)));
create unique index plans_name_unique       on plans       (school_id, lower(btrim(name)));

create or replace function only_school_id() returns bigint
language sql stable security definer set search_path = public as $$
  select case when count(*) = 1 then min(id) end from schools;
$$;

create or replace function current_school_id() returns bigint
language sql stable security definer set search_path = public as $$
  select case when count(*) = 1 then min(school_id) end from school_members where user_id = auth.uid();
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
    if v_school is null and exists (select 1 from school_members where user_id = auth.uid()) then
      raise exception 'Seu login está em mais de uma escola: escolha a escola antes de salvar.';
    elsif v_school is null then
      raise exception 'Seu login não está ligado a uma escola.';
    end if;
  else
    v_school := coalesce(new.school_id, only_school_id());
  end if;
  new.school_id := v_school;
  return new;
end $$;

do $$
declare
  t text;
begin
  foreach t in array array['instruments', 'rooms', 'plans', 'teachers', 'guardians', 'students', 'leads',
    'enrollments', 'slots', 'holidays']
  loop
    execute format('create trigger set_school_id before insert or update of school_id on %I '
                   'for each row execute function set_school_id()', t);
  end loop;
end $$;

create trigger set_school_id before insert or update of school_id on teacher_instruments
  for each row execute function set_school_id('teachers', 'teacher_id');
create trigger set_school_id before insert or update of school_id on enrollment_slots
  for each row execute function set_school_id('enrollments', 'enrollment_id');
create trigger set_school_id before insert or update of school_id on lessons
  for each row execute function set_school_id('teachers', 'teacher_id');
create trigger set_school_id before insert or update of school_id on attendance
  for each row execute function set_school_id('lessons', 'lesson_id');
create trigger set_school_id before insert or update of school_id on invoices
  for each row execute function set_school_id('enrollments', 'enrollment_id');
create trigger set_school_id before insert or update of school_id on payouts
  for each row execute function set_school_id('invoices', 'invoice_id');

alter table schools        enable row level security;
alter table school_members enable row level security;

create policy member_read_school on schools for select to authenticated
  using (id in (select school_id from school_members where user_id = auth.uid()));
create policy read_own_memberships on school_members for select to authenticated
  using (user_id = auth.uid());

revoke all on schools, school_members from anon;
revoke insert, update, delete, truncate on schools, school_members from authenticated;

revoke execute on function only_school_id() from public, anon, authenticated;
revoke execute on function set_school_id() from public, anon, authenticated;
revoke execute on function current_school_id() from public, anon;
grant execute on function current_school_id() to authenticated;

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
  insert into school_members (school_id, user_id, role)
  select only_school_id(), new.id, v_role
   where only_school_id() is not null;
  return new;
end $$;

create or replace function sync_member_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update school_members set role = new.role where user_id = new.id;
  return new;
end $$;

create trigger sync_member_role after update of role on profiles
  for each row when (old.role is distinct from new.role) execute function sync_member_role();

revoke execute on function sync_member_role() from public, anon, authenticated;

create or replace function join_teacher_school(p_teacher_id bigint, p_user uuid) returns void
language sql security definer set search_path = public as $$
  insert into school_members (school_id, user_id, role)
  select t.school_id, p.id, p.role
    from teachers t join profiles p on p.id = p_user
   where t.id = p_teacher_id
  on conflict (school_id, user_id) do nothing;
$$;

revoke execute on function join_teacher_school(bigint, uuid) from public, anon, authenticated;

create or replace function link_teacher_login(p_teacher_id bigint, p_email text)
returns void
language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode vincular professores';
  end if;
  select id into v_user from auth.users where lower(email) = lower(trim(p_email));
  if v_user is null then
    raise exception 'Nenhum login com o e-mail %. Crie o login no Supabase primeiro.', p_email;
  end if;
  update teachers set profile_id = v_user where id = p_teacher_id;
  update profiles set role = 'teacher' where id = v_user and role <> 'owner';
  perform join_teacher_school(p_teacher_id, v_user);
end $$;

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
    perform join_teacher_school(v_id, v_user);
  end if;

  return v_id;
end $$;

create or replace function check_attendance_change() returns trigger
language plpgsql set search_path = public as $$
declare
  v_lesson lessons;
begin
  if auth.uid() is null then
    return new;
  end if;
  if (new.lesson_id, new.student_id) is distinct from (old.lesson_id, old.student_id) and not is_owner() then
    raise exception 'Só o dono pode mudar os alunos de uma aula.';
  end if;
  if new.status is not distinct from old.status or new.status is null then
    return new;
  end if;
  select * into v_lesson from lessons where id = new.lesson_id;
  if v_lesson.status = 'cancelled' then
    raise exception 'Esta aula foi cancelada: não há presença para marcar.';
  end if;
  if exists (select 1 from holidays where school_id = v_lesson.school_id and date = v_lesson.date) then
    raise exception 'Este dia é feriado: não há presença para marcar.';
  end if;
  if v_lesson.date > school_today() then
    raise exception 'A presença só pode ser marcada a partir do dia da aula.';
  end if;
  return new;
end $$;

create or replace function schedule_makeup(p_lesson bigint, p_student bigint, p_date date, p_start time, p_room bigint)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_original lessons;
  v_current lessons;
  v_taken text;
  v_id bigint;
begin
  select * into v_original from lessons where id = p_lesson;
  if not found or not (is_owner() or v_original.teacher_id = my_teacher_id()) then
    raise exception 'Aula não encontrada.';
  end if;
  perform 1 from attendance
   where lesson_id = p_lesson and student_id = p_student and status = 'absent_makeup'
     for update;
  if not found then
    raise exception 'Só uma falta com reposição pode ter reposição agendada.';
  end if;
  if p_date is null or p_start is null or p_room is null then
    raise exception 'Informe a data, a hora e a sala da reposição.';
  end if;
  if not exists (select 1 from rooms where id = p_room and school_id = v_original.school_id) then
    raise exception 'Sala não encontrada.';
  end if;
  if p_date < school_today() then
    raise exception 'A reposição não pode ser numa data passada.';
  end if;
  if p_date + p_start < v_original.date + v_original.start_time + make_interval(mins => v_original.duration_min) then
    raise exception 'A reposição tem que ser depois da aula perdida.';
  end if;
  if exists (select 1 from holidays where school_id = v_original.school_id and date = p_date) then
    raise exception 'Este dia é feriado: escolha outra data para a reposição.';
  end if;

  v_current := makeup_of(p_lesson, p_student);
  if v_current.id is not null then
    if not lesson_untouched(v_current) then
      raise exception 'Esta reposição já foi registrada: não dá para remarcar.';
    end if;
    delete from lessons where id = v_current.id;
  end if;

  v_taken := lesson_time_taken(p_date, p_start, v_original.duration_min, v_original.teacher_id, p_student, p_room);
  if v_taken is not null then
    raise exception '%', v_taken;
  end if;

  insert into lessons (date, teacher_id, room_id, start_time, duration_min, makeup_for_id)
  values (p_date, v_original.teacher_id, p_room, p_start, v_original.duration_min, p_lesson)
  returning id into v_id;
  insert into attendance (lesson_id, student_id) values (v_id, p_student);
  return v_id;
end $$;
