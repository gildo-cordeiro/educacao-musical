create policy teacher_view_others on lessons for select to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('agenda_view_others', false))
  );

create policy teacher_view_others on attendance for select to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('agenda_view_others', false))
  );

create policy teacher_view_others on slots for select to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('agenda_view_others', false))
  );

create policy teacher_view_others on enrollment_slots for select to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('agenda_view_others', false))
  );

create or replace function teacher_name_of(p_teacher bigint) returns text
language sql stable security definer set search_path = public as $$
  select t.name
    from teachers t
   where t.id = p_teacher and t.school_id = current_school_id()
     and (is_owner() or t.id = my_teacher_id()
          or (my_teacher_id() is not null and teacher_allowed('agenda_view_others', false)));
$$;

revoke execute on function teacher_name_of(bigint) from public, anon;
grant execute on function teacher_name_of(bigint) to authenticated;

create or replace function check_lesson_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if is_owner() or auth.uid() is null then
    return new;
  end if;
  if (new.slot_id, new.date, new.teacher_id, new.room_id, new.start_time, new.duration_min, new.makeup_for_id, new.moved_from_id)
     is distinct from
     (old.slot_id, old.date, old.teacher_id, old.room_id, old.start_time, old.duration_min, old.makeup_for_id, old.moved_from_id) then
    raise exception 'Só o dono pode mudar o dia, o horário ou a sala de uma aula.';
  end if;
  if (new.status = 'cancelled') <> (old.status = 'cancelled') then
    if not teacher_allowed('lessons_cancel', false) then
      raise exception 'O administrador não liberou isso para o seu perfil.';
    end if;
    if old.moved_from_id is not null or exists (select 1 from lessons m where m.moved_from_id = old.id) then
      raise exception 'Só o dono pode cancelar ou reativar uma aula que foi movida.';
    end if;
  end if;
  return new;
end $$;
