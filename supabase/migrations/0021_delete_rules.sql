-- The owner can delete a record made by mistake, but never the school's history (ADR 0032):
-- a paid invoice, a payout, a marked attendance or a lesson that was held stays, and the record is deactivated
-- instead. Cascades would otherwise take invoices, payouts and attendance with a student or an enrollment.

create or replace function block_enrollment_delete() returns trigger
language plpgsql set search_path = public as $$
begin
  -- An undone payment reopens the invoice but keeps a payout already paid to the teacher (0012, 0014).
  if exists (select 1 from invoices i where i.enrollment_id = old.id
              and (i.status = 'paid' or exists (select 1 from payouts p where p.invoice_id = i.id))) then
    raise exception 'Esta matrícula tem mensalidade paga e não pode ser excluída. Encerre a matrícula.';
  end if;
  return old;
end $$;

create trigger block_enrollment_delete before delete on enrollments
  for each row execute function block_enrollment_delete();

create or replace function block_student_delete() returns trigger
language plpgsql set search_path = public as $$
begin
  if exists (select 1 from invoices i join enrollments e on e.id = i.enrollment_id
              where e.student_id = old.id
                and (i.status = 'paid' or exists (select 1 from payouts p where p.invoice_id = i.id)))
     or exists (select 1 from attendance where student_id = old.id and status is not null) then
    raise exception 'Este aluno tem mensalidade paga ou presença marcada e não pode ser excluído. Marque como inativo.';
  end if;
  if exists (select 1 from leads where student_id = old.id) then
    raise exception 'Este aluno veio de um interessado. Exclua o interessado antes ou marque o aluno como inativo.';
  end if;
  return old;
end $$;

create trigger block_student_delete before delete on students
  for each row execute function block_student_delete();

-- A guardian no screen can reach anymore would keep a name, phone and CPF forever.
create or replace function delete_orphan_guardian() returns trigger
language plpgsql set search_path = public as $$
begin
  delete from guardians g where g.id = old.guardian_id
     and not exists (select 1 from students s where s.guardian_id = g.id);
  return old;
end $$;

create trigger delete_orphan_guardian after delete on students
  for each row execute function delete_orphan_guardian();

-- A teacher with a login would be left with a profile that sees nothing; deactivating keeps it consistent.
create or replace function block_teacher_delete() returns trigger
language plpgsql set search_path = public as $$
begin
  if old.profile_id is not null then
    raise exception 'Este professor já tem acesso ao app e não pode ser excluído. Marque como inativo.';
  end if;
  return old;
end $$;

create trigger block_teacher_delete before delete on teachers
  for each row execute function block_teacher_delete();

-- Opening a day creates its lessons, so a slot made by mistake usually has some nobody touched yet.
create or replace function clear_untouched_lessons_of_slot() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from lessons l where l.slot_id = old.id and lesson_untouched(l);
  return old;
end $$;

create trigger clear_untouched_lessons_of_slot before delete on slots
  for each row execute function clear_untouched_lessons_of_slot();
