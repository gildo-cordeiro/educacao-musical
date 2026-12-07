-- Attendance and the lesson report, recorded by the teacher (issue #14, ADR 0022).

-- A lesson's students are the rows generate_lessons created: teachers can't insert attendance (no policy),
-- and this trigger stops anyone but the owner from moving a row to another student or lesson.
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
  if exists (select 1 from holidays where date = v_lesson.date) then
    raise exception 'Este dia é feriado: não há presença para marcar.';
  end if;
  if v_lesson.date > school_today() then
    raise exception 'A presença só pode ser marcada a partir do dia da aula.';
  end if;
  return new;
end $$;

create trigger trg_check_attendance_change
before update on attendance
for each row execute function check_attendance_change();

-- One call saves the whole lesson, so the report and the attendance never end up half saved.
-- Security invoker: RLS decides whose lessons the caller can record.
-- A lesson becomes 'held' once every student is marked; a make-up (#15) keeps its own status.
-- A note goes with a mark: an unmarked row doesn't count as touched (lesson_untouched), so a note alone could be lost.
create or replace function save_lesson_record(p_lesson bigint, p_report text, p_attendance jsonb)
returns void
language plpgsql security invoker set search_path = public as $$
declare
  v_entry jsonb;
begin
  if not exists (select 1 from lessons where id = p_lesson) then
    raise exception 'Aula não encontrada.';
  end if;

  for v_entry in select * from jsonb_array_elements(coalesce(p_attendance, '[]'::jsonb)) loop
    update attendance
       set status = (v_entry->>'status')::attendance_status,
           note = case when v_entry->>'status' is not null then nullif(btrim(v_entry->>'note'), '') end
     where lesson_id = p_lesson and student_id = (v_entry->>'student_id')::bigint;
    if not found then
      raise exception 'Esse aluno não está nesta aula.';
    end if;
  end loop;

  update lessons l
     set report = nullif(btrim(p_report), ''),
         status = case
           when l.status not in ('scheduled', 'held') then l.status
           when exists (select 1 from attendance a where a.lesson_id = l.id)
            and not exists (select 1 from attendance a where a.lesson_id = l.id and a.status is null) then 'held'
           else 'scheduled'
         end
   where l.id = p_lesson;
end $$;

revoke execute on function save_lesson_record(bigint, text, jsonb) from public, anon;
grant execute on function save_lesson_record(bigint, text, jsonb) to authenticated;
