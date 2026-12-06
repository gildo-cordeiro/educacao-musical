alter table leads add constraint leads_enrolled_needs_student
  check (status <> 'enrolled' or student_id is not null);

create index leads_upcoming_trials on leads (trial_class_at) where status = 'scheduled';

-- RLS can't limit which columns a teacher changes, so a trigger keeps them to the trial result.
create or replace function guard_teacher_lead_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if is_owner() or auth.uid() is null then
    return new;
  end if;
  if (new.name, new.phone, new.instrument_id, new.trial_class_at, new.teacher_id, new.student_id)
     is distinct from
     (old.name, old.phone, old.instrument_id, old.trial_class_at, old.teacher_id, old.student_id) then
    raise exception 'O professor só pode registrar o resultado da aula experimental.';
  end if;
  if new.status = 'enrolled' or old.status = 'enrolled' then
    raise exception 'Só o dono pode matricular o interessado.';
  end if;
  return new;
end $$;

create trigger trg_guard_teacher_lead_update
before update on leads
for each row execute function guard_teacher_lead_update();
