create or replace function active_role() returns user_role
language plpgsql stable security definer set search_path = public as $$
declare
  v_wanted text := nullif(btrim(coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-role', '')), '');
  v_roles user_role[];
begin
  select array_agg(role) into v_roles from user_roles where user_id = auth.uid() and left_at is null;
  if v_wanted is null then
    return case when cardinality(v_roles) = 1 then v_roles[1] end;
  end if;
  return (select r from unnest(v_roles) r where r::text = v_wanted);
end $$;

revoke execute on function active_role() from public, anon, authenticated;

create or replace function is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(active_role() = 'owner', false);
$$;

create or replace function my_teacher_id() returns bigint
language sql stable security definer set search_path = public as $$
  select t.id from teachers t
   where t.profile_id = auth.uid() and t.school_id = current_school_id() and active_role() = 'teacher';
$$;

do $$
declare
  t text;
begin
  foreach t in array array['attendance', 'enrollment_slots', 'enrollments', 'guardians', 'holidays', 'instruments',
                           'invoices', 'leads', 'lessons', 'payouts', 'plans', 'rooms', 'slots', 'students',
                           'teacher_instruments', 'teachers'] loop
    execute format('drop policy owner_all on %I', t);
    execute format('create policy owner_all on %I for all to authenticated '
                   'using ((select is_owner()) and school_id = (select current_school_id())) '
                   'with check ((select is_owner()) and school_id = (select current_school_id()))', t);
  end loop;
end $$;

create or replace function is_in_my_school(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from user_roles where user_id = p_user and school_id = current_school_id());
$$;

revoke execute on function is_in_my_school(uuid) from public, anon;
grant execute on function is_in_my_school(uuid) to authenticated;

drop policy owner_all on profiles;
create policy owner_all on profiles for all to authenticated
  using ((select is_owner()) and is_in_my_school(id))
  with check ((select is_owner()) and is_in_my_school(id));

drop policy read_holidays on holidays;
create policy read_holidays on holidays for select to authenticated using (school_id = (select current_school_id()));
drop policy teacher_read_instruments on instruments;
create policy teacher_read_instruments on instruments for select to authenticated
  using (school_id = (select current_school_id()));
drop policy teacher_read_plans on plans;
create policy teacher_read_plans on plans for select to authenticated using (school_id = (select current_school_id()));
drop policy teacher_read_rooms on rooms;
create policy teacher_read_rooms on rooms for select to authenticated using (school_id = (select current_school_id()));
drop policy teacher_read_teacher_instruments on teacher_instruments;
create policy teacher_read_teacher_instruments on teacher_instruments for select to authenticated
  using (school_id = (select current_school_id()));

drop policy teacher_read_self on teachers;
create policy teacher_read_self on teachers for select to authenticated using (id = (select my_teacher_id()));
drop policy teacher_read_lessons on lessons;
create policy teacher_read_lessons on lessons for select to authenticated using (teacher_id = (select my_teacher_id()));
drop policy teacher_update_lessons on lessons;
create policy teacher_update_lessons on lessons for update to authenticated
  using (teacher_id = (select my_teacher_id())) with check (teacher_id = (select my_teacher_id()));
drop policy teacher_read_leads on leads;
create policy teacher_read_leads on leads for select to authenticated using (teacher_id = (select my_teacher_id()));
drop policy teacher_update_leads on leads;
create policy teacher_update_leads on leads for update to authenticated
  using (teacher_id = (select my_teacher_id())) with check (teacher_id = (select my_teacher_id()));
drop policy teacher_read_slots on slots;
create policy teacher_read_slots on slots for select to authenticated using (teacher_id = (select my_teacher_id()));
drop policy teacher_read_attendance on attendance;
create policy teacher_read_attendance on attendance for select to authenticated
  using (exists (select 1 from lessons l where l.id = attendance.lesson_id and l.teacher_id = (select my_teacher_id())));
drop policy teacher_update_attendance on attendance;
create policy teacher_update_attendance on attendance for update to authenticated
  using (exists (select 1 from lessons l where l.id = attendance.lesson_id and l.teacher_id = (select my_teacher_id())))
  with check (exists (select 1 from lessons l where l.id = attendance.lesson_id and l.teacher_id = (select my_teacher_id())));

create or replace view teacher_enrollments with (security_barrier = true) as
  select id, student_id, instrument_id, teacher_id, plan_id, start_date, due_day, status, created_at
    from enrollments
   where teacher_id = (select my_teacher_id());

create or replace function check_slot_for_enrollment(p_slot bigint, e enrollments) returns void
language plpgsql security definer set search_path = public as $$
declare
  s slots;
begin
  select * into s from slots where id = p_slot and school_id = e.school_id for update;
  if not found then
    raise exception 'Cadastro não encontrado.';
  end if;
  if s.teacher_id <> e.teacher_id then
    raise exception 'O horário de % é de outro professor.', slot_label(s);
  end if;
  if e.status <> 'active' then
    return;
  end if;
  if not s.active then
    raise exception 'O horário de % está desativado.', slot_label(s);
  end if;
  if slot_taken(s.id, e.id) >= s.capacity then
    raise exception 'O horário de % já está cheio.', slot_label(s);
  end if;
  if exists (
    select 1 from enrollment_slots es
      join enrollments o on o.id = es.enrollment_id
      join slots x on x.id = es.slot_id
     where o.student_id = e.student_id and o.status = 'active' and o.id <> e.id
       and x.weekday = s.weekday
       and minute_range(x.start_time, x.duration_min) && minute_range(s.start_time, s.duration_min)
  ) then
    raise exception 'O aluno já tem outra aula nesse horário (%).', slot_label(s);
  end if;
end $$;

create or replace function verify_same_school() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  i int := 0;
  v_id bigint;
  v_school bigint;
begin
  while i < tg_nargs loop
    v_id := (to_jsonb(new) ->> tg_argv[i])::bigint;
    if v_id is not null then
      execute format('select school_id from %I where id = $1', tg_argv[i + 1]) into v_school using v_id;
      if v_school is distinct from new.school_id then
        raise exception 'Cadastro não encontrado.';
      end if;
    end if;
    i := i + 2;
  end loop;
  return new;
end $$;

revoke execute on function verify_same_school() from public, anon, authenticated;

do $$
declare
  r record;
begin
  for r in
    select c.conrelid::regclass::text as tbl,
           string_agg(format('%L, %L', a.attname, c.confrelid::regclass::text), ', ' order by a.attname) as args,
           string_agg(quote_ident(a.attname), ', ' order by a.attname) as cols
      from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where c.contype = 'f' and c.connamespace = 'public'::regnamespace and cardinality(c.conkey) = 1
       and c.confrelid <> 'schools'::regclass
       and exists (select 1 from pg_attribute s where s.attrelid = c.conrelid and s.attname = 'school_id' and not s.attisdropped)
       and exists (select 1 from pg_attribute s where s.attrelid = c.confrelid and s.attname = 'school_id' and not s.attisdropped)
     group by c.conrelid
  loop
    execute format('create trigger verify_same_school before insert or update of school_id, %s on %I '
                   'for each row execute function verify_same_school(%s)', r.cols, r.tbl, r.args);
  end loop;
end $$;

create or replace function generate_invoices(p_month date) returns integer
language plpgsql security definer set search_path = public as $$
declare
  v_month date := date_trunc('month', p_month)::date;
  v_count int;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode gerar mensalidades';
  end if;
  insert into invoices (enrollment_id, reference_month, due_date, amount)
  select e.id, v_month, invoice_due_date(v_month, e.due_day, e.start_date), e.monthly_fee
    from enrollments e
   where e.status = 'active' and v_month >= first_billing_month(e.start_date, e.created_at)
     and (auth.uid() is null or e.school_id = current_school_id())
  on conflict (enrollment_id, reference_month) do nothing;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

create or replace function generate_lessons(p_date date) returns integer
language plpgsql security definer set search_path = public as $$
declare
  v_count int;
  v_all boolean := auth.uid() is null;
  v_school bigint := current_school_id();
begin
  if not v_all and active_role() is null then
    raise exception 'Seu login não tem um perfil ativo nesta escola.';
  end if;
  insert into lessons (slot_id, date, teacher_id, room_id, start_time, duration_min)
  select s.id, p_date, s.teacher_id, s.room_id, s.start_time, s.duration_min
    from slots s
   where s.active and s.weekday = extract(dow from p_date)
     and (v_all or s.school_id = v_school)
     and exists (select 1 from slot_students_on(s.id, p_date))
  on conflict (slot_id, date) do nothing;
  get diagnostics v_count = row_count;

  if p_date >= school_today() then
    delete from attendance a
     using lessons l
     where a.lesson_id = l.id and l.date = p_date and l.slot_id is not null and l.status = 'scheduled'
       and (v_all or l.school_id = v_school)
       and a.status is null
       and a.student_id not in (select student_id from slot_students_on(l.slot_id, p_date));
    delete from lessons l
     where l.date = p_date and l.slot_id is not null and lesson_untouched(l)
       and (v_all or l.school_id = v_school)
       and not exists (select 1 from slot_students_on(l.slot_id, p_date));
  end if;

  insert into attendance (lesson_id, student_id)
  select l.id, st.student_id
    from lessons l join slots s on s.id = l.slot_id
         cross join lateral slot_students_on(l.slot_id, p_date) st
   where l.date = p_date and s.active and l.status = 'scheduled'
     and (v_all or l.school_id = v_school)
  on conflict (lesson_id, student_id) do nothing;

  return v_count;
end $$;

create or replace function teacher_emails()
returns table (teacher_id bigint, email text, invite_pending boolean)
language sql stable security definer set search_path = public as $$
  select t.id, u.email::text,
         u.email_confirmed_at is null or coalesce((u.raw_user_meta_data->>'needs_password')::boolean, false)
  from teachers t join auth.users u on u.id = t.profile_id
  where is_owner() and t.school_id = current_school_id();
$$;

create or replace function mark_payouts_paid(p_ids bigint[], p_paid_on date) returns integer
language plpgsql security definer set search_path = public as $$
declare
  v_count int;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode registrar repasses';
  end if;
  if p_paid_on is null then
    raise exception 'Informe a data do pagamento';
  end if;
  if p_paid_on > current_date then
    raise exception 'A data do pagamento não pode ser no futuro';
  end if;
  update payouts set status = 'paid', paid_on = p_paid_on
   where id = any(p_ids) and status = 'pending'
     and (auth.uid() is null or school_id = current_school_id());
  get diagnostics v_count = row_count;
  return v_count;
end $$;

create or replace function undo_payout_payment(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode registrar repasses';
  end if;
  if auth.uid() is not null and not exists (select 1 from payouts where id = p_id and school_id = current_school_id()) then
    raise exception 'Repasse não encontrado.';
  end if;
  update payouts set status = 'pending', paid_on = null where id = p_id and status = 'paid';
  delete from payouts p
   using invoices i
   where p.id = p_id and i.id = p.invoice_id and p.status = 'pending' and i.status <> 'paid';
end $$;

create or replace function check_teacher_invite(p_teacher_id bigint, p_email text)
returns table (teacher_name text, current_profile_id uuid)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_owner() then
    raise exception 'Só o dono pode convidar professores';
  end if;
  if not exists (select 1 from teachers where id = p_teacher_id and school_id = current_school_id()) then
    raise exception 'Professor não encontrado';
  end if;
  if exists (select 1 from teachers t join auth.users u on u.id = t.profile_id
             where lower(u.email) = lower(trim(p_email)) and t.id <> p_teacher_id) then
    if p_email like '%@tel.invalid' then
      raise exception 'Esse celular já é o login de outro professor.';
    end if;
    raise exception 'O e-mail % já está ligado a outro professor.', trim(p_email);
  end if;
  return query select t.name, t.profile_id from teachers t where t.id = p_teacher_id;
end $$;

create or replace function link_teacher_login(p_teacher_id bigint, p_email text) returns void
language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode vincular professores';
  end if;
  if auth.uid() is not null
     and not exists (select 1 from teachers where id = p_teacher_id and school_id = current_school_id()) then
    raise exception 'Professor não encontrado';
  end if;
  select id into v_user from auth.users where lower(email) = lower(trim(p_email));
  if v_user is null then
    raise exception 'Nenhum login com o e-mail %. Crie o login no Supabase primeiro.', p_email;
  end if;
  update teachers set profile_id = v_user where id = p_teacher_id;
  update profiles set role = 'teacher' where id = v_user and role <> 'owner';
  perform join_teacher_school(p_teacher_id, v_user);
end $$;

create or replace function save_teacher(p_id bigint, p_name text, p_phone text, p_pix_key text,
                                        p_payout_percentage numeric, p_active boolean,
                                        p_instrument_ids bigint[], p_email text) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_id bigint := p_id;
  v_user uuid;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode cadastrar professores';
  end if;
  if v_id is not null and auth.uid() is not null
     and not exists (select 1 from teachers where id = v_id and school_id = current_school_id()) then
    raise exception 'Professor não encontrado';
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

create or replace function unschedule_makeup(p_lesson bigint, p_student bigint) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_original lessons;
  v_current lessons;
begin
  select * into v_original from lessons where id = p_lesson and school_id = current_school_id();
  if not found or not (is_owner() or v_original.teacher_id = my_teacher_id()) then
    raise exception 'Aula não encontrada.';
  end if;
  v_current := makeup_of(p_lesson, p_student);
  if v_current.id is null then
    raise exception 'Esta falta não tem reposição agendada.';
  end if;
  if not lesson_untouched(v_current) then
    raise exception 'Esta reposição já foi registrada: não dá para desmarcar.';
  end if;
  delete from lessons where id = v_current.id;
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
  select * into v_original from lessons where id = p_lesson and school_id = current_school_id();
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

alter table daily_summary_runs add column school_id bigint references schools(id) on delete cascade;
update daily_summary_runs set school_id = (select min(id) from schools);
delete from daily_summary_runs where school_id is null;
alter table daily_summary_runs alter column school_id set not null;
alter table daily_summary_runs drop constraint daily_summary_runs_pkey;
alter table daily_summary_runs add primary key (school_id, day);

create or replace function daily_notifications() returns table (user_id uuid, title text, body text)
language plpgsql security definer set search_path = public as $$
declare
  v_today date := school_today();
  v_school bigint;
  v_due_count int; v_due numeric;
  v_late_count int; v_late numeric;
  v_payouts_count int; v_payouts numeric;
  v_lines text[];
begin
  if auth.uid() is not null then
    raise exception 'Só o envio automático pode gerar o resumo';
  end if;
  perform generate_invoices(v_today);

  for v_school in
    select s.id from schools s
     where not exists (select 1 from daily_summary_runs r where r.school_id = s.id and r.day = v_today)
       and exists (select 1 from user_roles m join push_subscriptions p on p.user_id = m.user_id
                    where m.school_id = s.id and m.role = 'owner' and m.left_at is null)
     order by s.id
  loop
    v_lines := '{}';
    select count(*), coalesce(sum(amount), 0) into v_due_count, v_due
      from invoices where school_id = v_school and status = 'open' and due_date = v_today;
    select count(*), coalesce(sum(amount), 0) into v_late_count, v_late
      from invoices where school_id = v_school and status = 'open' and due_date < v_today;
    select count(*), coalesce(sum(amount), 0) into v_payouts_count, v_payouts
      from payouts where school_id = v_school and status = 'pending';

    if v_due_count > 0 then
      v_lines := v_lines || format('Vencem hoje: %s %s (%s)', v_due_count,
        case when v_due_count = 1 then 'mensalidade' else 'mensalidades' end, brl(v_due));
    end if;
    if v_late_count > 0 then
      v_lines := v_lines || format('Atrasadas: %s (%s)', v_late_count, brl(v_late));
    end if;
    if v_payouts_count > 0 then
      v_lines := v_lines || format('Repasses a pagar: %s (%s)', v_payouts_count, brl(v_payouts));
    end if;
    continue when cardinality(v_lines) = 0;

    insert into daily_summary_runs (school_id, day) values (v_school, v_today) on conflict do nothing;
    continue when not found;

    return query
    select m.user_id, 'Resumo do dia'::text, array_to_string(v_lines, E'\n')
      from user_roles m
     where m.school_id = v_school and m.role = 'owner' and m.left_at is null
       and exists (select 1 from push_subscriptions s where s.user_id = m.user_id);
  end loop;
end $$;
