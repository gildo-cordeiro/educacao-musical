-- Moving a single lesson (issue #174, ADR 0058): the day it leaves stays as a cancelled lesson of its slot
-- (so opening the day doesn't recreate it) and the new one is a lesson with no slot that points back to it.
alter table lessons
  add column moved_from_id bigint references lessons(id) on delete set null,
  add constraint lessons_moved_from_other check (moved_from_id is distinct from id);

create unique index lessons_moved_from on lessons (moved_from_id) where moved_from_id is not null;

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
    raise exception 'Só o dono pode cancelar uma aula.';
  end if;
  return new;
end $$;
