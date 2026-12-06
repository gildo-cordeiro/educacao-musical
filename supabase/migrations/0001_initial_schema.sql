-- =====================================================================
-- Music School App - initial schema (MVP)
-- Paste this whole file into the Supabase SQL Editor and click "Run".
-- Creates the tables, access rules (RLS) and seed data.
-- =====================================================================

create extension if not exists btree_gist;

-- ---------- Enums ----------
create type user_role         as enum ('owner', 'teacher');
create type price_tier        as enum ('drums', 'standard');
create type lead_status       as enum ('scheduled', 'attended', 'enrolled', 'dropped');
create type enrollment_status as enum ('active', 'ended');
create type slot_kind         as enum ('individual', 'group');
create type lesson_status     as enum ('scheduled', 'held', 'cancelled', 'makeup');
create type attendance_status as enum ('present', 'absent', 'absent_makeup');
create type invoice_status    as enum ('open', 'paid');
create type payment_method    as enum ('pix', 'cash', 'card');
create type payout_status     as enum ('pending', 'paid');

-- ---------- App users (one per Supabase login) ----------
create table profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  name       text not null,
  phone      text,
  role       user_role not null default 'teacher',
  created_at timestamptz not null default now()
);

create or replace function is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'owner');
$$;

-- ---------- Basic records ----------
create table instruments (
  id         bigint generated always as identity primary key,
  name       text not null unique,
  price_tier price_tier not null default 'standard'
);

create table rooms (
  id   bigint generated always as identity primary key,
  name text not null unique
);

create table plans (
  id               bigint generated always as identity primary key,
  name             text not null unique,
  classes_per_week smallint not null check (classes_per_week between 1 and 7),
  drums_price      numeric(10,2) not null,
  standard_price   numeric(10,2) not null
);

create table teachers (
  id                bigint generated always as identity primary key,
  profile_id        uuid unique references profiles(id) on delete set null,
  name              text not null,
  phone             text,
  pix_key           text,
  payout_percentage numeric(5,2) not null default 50,
  active            boolean not null default true
);

create table teacher_instruments (
  teacher_id    bigint references teachers(id) on delete cascade,
  instrument_id bigint references instruments(id) on delete cascade,
  primary key (teacher_id, instrument_id)
);

create or replace function my_teacher_id() returns bigint
language sql stable security definer set search_path = public as $$
  select id from teachers where profile_id = auth.uid();
$$;

create table guardians (
  id    bigint generated always as identity primary key,
  name  text not null,
  phone text,
  cpf   text
);

create table students (
  id            bigint generated always as identity primary key,
  name          text not null,
  birth_date    date,
  phone         text,
  instagram     text,
  special_needs text,  -- sensitive (LGPD): only the owner and the student's teachers
  guardian_id   bigint references guardians(id) on delete set null,
  active        boolean not null default true,
  created_at    timestamptz not null default now()
);

create table leads (
  id             bigint generated always as identity primary key,
  name           text not null,
  phone          text,
  instrument_id  bigint references instruments(id),
  trial_class_at timestamptz,
  teacher_id     bigint references teachers(id),
  status         lead_status not null default 'scheduled',
  student_id     bigint references students(id),  -- set when the lead enrolls
  created_at     timestamptz not null default now()
);

-- ---------- Enrollments and weekly slots ----------
create table enrollments (
  id            bigint generated always as identity primary key,
  student_id    bigint not null references students(id) on delete cascade,
  instrument_id bigint not null references instruments(id),
  teacher_id    bigint not null references teachers(id),
  plan_id       bigint not null references plans(id),
  monthly_fee   numeric(10,2) not null,  -- frozen here so price changes don't alter the past
  start_date    date not null default current_date,
  due_day       smallint not null check (due_day between 1 and 31),
  status        enrollment_status not null default 'active'
);

-- Minutes of the day taken by a class (used to detect overlaps)
create or replace function minute_range(t time, duration int) returns int4range
language sql immutable as $$
  select int4range((extract(hour from t) * 60 + extract(minute from t))::int,
                   (extract(hour from t) * 60 + extract(minute from t))::int + duration);
$$;

create table slots (
  id           bigint generated always as identity primary key,
  teacher_id   bigint not null references teachers(id),
  room_id      bigint not null references rooms(id),
  weekday      smallint not null check (weekday between 0 and 6), -- 0 = Sunday
  start_time   time not null,
  duration_min smallint not null default 60,
  kind         slot_kind not null default 'individual',
  capacity     smallint not null default 1 check (capacity >= 1),
  active       boolean not null default true,
  -- a room can't host two classes at the same time
  exclude using gist (room_id with =, weekday with =,
                      minute_range(start_time, duration_min) with &&) where (active),
  -- a teacher can't teach two classes at the same time
  exclude using gist (teacher_id with =, weekday with =,
                      minute_range(start_time, duration_min) with &&) where (active)
);

create table enrollment_slots (
  enrollment_id bigint references enrollments(id) on delete cascade,
  slot_id       bigint references slots(id) on delete cascade,
  primary key (enrollment_id, slot_id)
);

-- ---------- Lessons, attendance and reports ----------
create table lessons (
  id            bigint generated always as identity primary key,
  slot_id       bigint not null references slots(id),
  date          date not null,
  status        lesson_status not null default 'scheduled',
  report        text,
  makeup_for_id bigint references lessons(id),  -- for a makeup lesson, the lesson it replaces
  unique (slot_id, date)
);

create table attendance (
  id         bigint generated always as identity primary key,
  lesson_id  bigint not null references lessons(id) on delete cascade,
  student_id bigint not null references students(id) on delete cascade,
  status     attendance_status not null default 'present',
  note       text,
  unique (lesson_id, student_id)
);

-- ---------- Finances (owner only) ----------
create table invoices (
  id              bigint generated always as identity primary key,
  enrollment_id   bigint not null references enrollments(id) on delete cascade,
  reference_month date not null,  -- always the 1st of the month
  due_date        date not null,
  amount          numeric(10,2) not null,
  status          invoice_status not null default 'open',
  paid_on         date,
  payment_method  payment_method,
  card_fee        numeric(10,2) not null default 0,
  unique (enrollment_id, reference_month)
);

-- "Overdue" is not stored: it is computed (open and past the due date)
create view invoices_with_status with (security_invoker = true) as
select i.*,
       case when i.status = 'paid' then 'paid'
            when i.due_date < current_date then 'overdue'
            when i.due_date <= current_date + 5 then 'due_soon'
            else 'open' end as computed_status
from invoices i;

create table payouts (
  id         bigint generated always as identity primary key,
  teacher_id bigint not null references teachers(id),
  invoice_id bigint not null unique references invoices(id) on delete cascade,
  amount     numeric(10,2) not null,
  status     payout_status not null default 'pending',
  paid_on    date
);

-- When an invoice becomes paid, create the teacher's payout.
-- If it goes back to open, remove the payout (if not paid out yet).
create or replace function create_payout() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_teacher bigint; v_pct numeric;
begin
  if new.status = 'paid' and (old is null or old.status <> 'paid') then
    select t.id, t.payout_percentage into v_teacher, v_pct
      from enrollments e join teachers t on t.id = e.teacher_id
     where e.id = new.enrollment_id;
    insert into payouts (teacher_id, invoice_id, amount)
    values (v_teacher, new.id, round(new.amount * v_pct / 100, 2))
    on conflict (invoice_id) do nothing;
  elsif new.status <> 'paid' and old is not null and old.status = 'paid' then
    delete from payouts where invoice_id = new.id and status = 'pending';
  end if;
  return new;
end $$;

create trigger trg_create_payout
after insert or update of status on invoices
for each row execute function create_payout();

-- Creates a month's invoices for every active enrollment.
-- Example: select generate_invoices('2027-01-01');
create or replace function generate_invoices(p_month date) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_month date := date_trunc('month', p_month)::date;
  v_count int;
begin
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode gerar mensalidades';  -- shown to the user, so in Portuguese
  end if;
  insert into invoices (enrollment_id, reference_month, due_date, amount)
  select e.id, v_month,
         -- due on the chosen day; if the month is shorter (e.g. 31 in February), the last day
         least(v_month + (e.due_day - 1),
               (v_month + interval '1 month - 1 day')::date),
         e.monthly_fee
    from enrollments e
   where e.status = 'active' and e.start_date < v_month + interval '1 month'
  on conflict (enrollment_id, reference_month) do nothing;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

-- =====================================================================
-- Row Level Security
-- Owner: reads and writes everything.
-- Teacher: reads basic records, their own slots and students, and
--          records attendance/reports for their own lessons.
--          Sees nothing financial.
-- =====================================================================
alter table profiles            enable row level security;
alter table instruments         enable row level security;
alter table rooms               enable row level security;
alter table plans               enable row level security;
alter table teachers            enable row level security;
alter table teacher_instruments enable row level security;
alter table guardians           enable row level security;
alter table students            enable row level security;
alter table leads               enable row level security;
alter table enrollments         enable row level security;
alter table slots               enable row level security;
alter table enrollment_slots    enable row level security;
alter table lessons             enable row level security;
alter table attendance          enable row level security;
alter table invoices            enable row level security;
alter table payouts             enable row level security;

-- Owner can do everything on every table
do $$
declare t text;
begin
  foreach t in array array['profiles','instruments','rooms','plans','teachers',
    'teacher_instruments','guardians','students','leads','enrollments',
    'slots','enrollment_slots','lessons','attendance','invoices','payouts']
  loop
    execute format('create policy owner_all on %I for all to authenticated using (is_owner()) with check (is_owner())', t);
  end loop;
end $$;

-- Students with an active enrollment with the logged-in teacher
create or replace function is_my_student(p_student bigint) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from enrollments
                  where student_id = p_student and teacher_id = my_teacher_id()
                    and status = 'active');
$$;

create or replace function is_my_slot(p_slot bigint) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from slots where id = p_slot and teacher_id = my_teacher_id());
$$;

create policy read_own_profile on profiles for select to authenticated using (id = auth.uid());
create policy teacher_read_instruments on instruments for select to authenticated using (true);
create policy teacher_read_rooms on rooms for select to authenticated using (true);
create policy teacher_read_plans on plans for select to authenticated using (true);
create policy teacher_read_teachers on teachers for select to authenticated using (true);
create policy teacher_read_teacher_instruments on teacher_instruments for select to authenticated using (true);
create policy teacher_read_students on students for select to authenticated using (is_my_student(id));
create policy teacher_read_guardians on guardians for select to authenticated
  using (exists (select 1 from students s where s.guardian_id = guardians.id and is_my_student(s.id)));
create policy teacher_read_leads on leads for select to authenticated using (teacher_id = my_teacher_id());
create policy teacher_update_leads on leads for update to authenticated
  using (teacher_id = my_teacher_id()) with check (teacher_id = my_teacher_id());
create policy teacher_read_enrollments on enrollments for select to authenticated using (teacher_id = my_teacher_id());
create policy teacher_read_slots on slots for select to authenticated using (teacher_id = my_teacher_id());
create policy teacher_read_enrollment_slots on enrollment_slots for select to authenticated
  using (is_my_slot(slot_id));

create policy teacher_lessons on lessons for all to authenticated
  using (is_my_slot(slot_id)) with check (is_my_slot(slot_id));
create policy teacher_attendance on attendance for all to authenticated
  using (exists (select 1 from lessons l where l.id = lesson_id and is_my_slot(l.slot_id)))
  with check (exists (select 1 from lessons l where l.id = lesson_id and is_my_slot(l.slot_id)));

-- (invoices and payouts: no teacher policy = teachers see nothing)

-- =====================================================================
-- New login -> app profile.
-- The FIRST login ever created becomes "owner"; later ones become "teacher".
-- =====================================================================
create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, name, role)
  values (new.id,
          coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1)),
          case when exists (select 1 from profiles where role = 'owner')
               then 'teacher'::user_role else 'owner'::user_role end);
  return new;
end $$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function handle_new_user();

-- =====================================================================
-- Link a teacher record to their login (by e-mail). Owner only.
-- Create the teacher's login first in Supabase (Authentication > Users).
-- =====================================================================
create or replace function link_teacher_login(p_teacher_id bigint, p_email text)
returns void
language plpgsql security definer set search_path = public as $$
declare v_user uuid;
begin
  -- auth.uid() is null in the SQL Editor (admin), so the owner check is skipped there
  if not is_owner() and auth.uid() is not null then
    raise exception 'Só o dono pode vincular professores';
  end if;
  select id into v_user from auth.users where lower(email) = lower(trim(p_email));
  if v_user is null then
    raise exception 'Nenhum login com o e-mail %. Crie o login no Supabase primeiro.', p_email;
  end if;
  update teachers set profile_id = v_user where id = p_teacher_id;
  update profiles set role = 'teacher' where id = v_user and role <> 'owner';
end $$;

-- Login e-mail of each teacher (owner only)
create or replace function teacher_emails()
returns table (teacher_id bigint, email text)
language sql stable security definer set search_path = public as $$
  select t.id, u.email::text from teachers t join auth.users u on u.id = t.profile_id
  where is_owner();
$$;

-- =====================================================================
-- Seed data (names are shown in the app, so they are in Portuguese)
-- =====================================================================
insert into instruments (name, price_tier) values
  ('Teclado','standard'), ('Bateria','drums'), ('Violão','standard'),
  ('Guitarra','standard'), ('Contrabaixo','standard'), ('Ukulele','standard');

insert into plans (name, classes_per_week, drums_price, standard_price) values
  ('Start', 1, 70, 60), ('Comfort', 2, 140, 120), ('Intensivo', 3, 210, 180);

insert into rooms (name) values ('Sala 1'), ('Sala 2'), ('Sala 3'), ('Sala 4');
