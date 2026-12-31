create policy teacher_insert_own_slots on slots for insert to authenticated
  with check (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and (select teacher_allowed('slots_manage', false))
  );

create policy teacher_manage_own_slots on slots for update to authenticated
  using (teacher_id = (select my_teacher_id()) and (select teacher_allowed('slots_manage', false)))
  with check (school_id = (select current_school_id()) and teacher_id = (select my_teacher_id()));

create policy teacher_delete_own_slots on slots for delete to authenticated
  using (teacher_id = (select my_teacher_id()) and (select teacher_allowed('slots_manage', false)));

create or replace function keep_slot_for_teachers() returns trigger
language plpgsql set search_path = public as $$
begin
  if my_teacher_id() is not null
     and (new.teacher_id, new.room_id, new.weekday, new.start_time, new.duration_min, new.kind, new.capacity, new.active)
         is distinct from (old.teacher_id, old.room_id, old.weekday, old.start_time, old.duration_min, old.kind, old.capacity, old.active)
     and not teacher_allowed('slots_manage', false) then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  return new;
end $$;

create or replace function protect_slot_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if my_teacher_id() is not null
     and (select true from slots s where s.id = old.id for update)
     and exists (select 1 from enrollment_slots es join enrollments e on e.id = es.enrollment_id
                  where es.slot_id = old.id and e.status = 'active') then
    raise exception 'Este horário tem alunos matriculados: tire-os nas matrículas antes.';
  end if;
  return old;
end $$;

create trigger protect_slot_delete before delete on slots
  for each row execute function protect_slot_delete();

create or replace function slot_taken_spots(p_slot bigint, p_except bigint) returns integer
language sql stable security definer set search_path = public as $$
  select count(*)::integer
    from slots s
    join enrollment_slots es on es.slot_id = s.id
    join enrollments e on e.id = es.enrollment_id
   where s.id = p_slot and s.school_id = current_school_id()
     and (is_owner() or s.teacher_id = my_teacher_id())
     and e.status = 'active' and e.id <> p_except;
$$;

revoke execute on function slot_taken_spots(bigint, bigint) from public, anon;
grant execute on function slot_taken_spots(bigint, bigint) to authenticated;

create or replace function clear_untouched_lessons_of_slot(p_slot bigint, p_from date) returns integer
language sql security definer set search_path = public as $$
  with gone as (
    delete from lessons l using slots s
     where s.id = p_slot and l.slot_id = s.id and s.school_id = current_school_id()
       and (is_owner() or (s.teacher_id = my_teacher_id() and teacher_allowed('slots_manage', false)))
       and (p_from is null or l.date >= p_from) and lesson_untouched(l)
    returning 1
  )
  select count(*)::integer from gone;
$$;

revoke execute on function clear_untouched_lessons_of_slot(bigint, date) from public, anon;
grant execute on function clear_untouched_lessons_of_slot(bigint, date) to authenticated;
