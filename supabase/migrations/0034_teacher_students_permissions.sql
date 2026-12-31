create or replace view teacher_guardians with (security_barrier) as
select g.id, g.name, g.phone
  from guardians g
 where g.school_id = current_school_id()
   and (exists (select 1 from students s where s.guardian_id = g.id and is_my_student(s.id))
        or (my_teacher_id() is not null
            and ((select teacher_allowed('students_view_others', false)) or (select teacher_allowed('students_manage', false)))));

create policy teacher_view_others on students for select to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and ((select teacher_allowed('students_view_others', false)) or (select teacher_allowed('students_manage', false)))
  );
create policy teacher_manage_insert on students for insert to authenticated
  with check (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_manage', false)));
create policy teacher_manage_update on students for update to authenticated
  using (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_manage', false)))
  with check (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_manage', false)));
create policy teacher_delete on students for delete to authenticated
  using (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_delete', false)));

create policy teacher_read_guardians_for_writing on guardians for select to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and ((select teacher_allowed('guardian_cpf_view', false)) or (select teacher_allowed('students_manage', false)))
    and ((select teacher_allowed('students_view_others', false)) or (select teacher_allowed('students_manage', false))
         or exists (select 1 from students s where s.guardian_id = guardians.id and is_my_student(s.id)))
  );
create policy teacher_manage_insert on guardians for insert to authenticated
  with check (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_manage', false)));
create policy teacher_manage_update on guardians for update to authenticated
  using (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_manage', false)))
  with check (school_id = (select current_school_id()) and (select my_teacher_id()) is not null and (select teacher_allowed('students_manage', false)));

create or replace function block_student_delete() returns trigger
language plpgsql security definer set search_path = public as $$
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

create or replace function delete_orphan_guardian() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from guardians g where g.id = old.guardian_id
     and not exists (select 1 from students s where s.guardian_id = g.id);
  return old;
end $$;

create or replace function protect_guardian_cpf() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if my_teacher_id() is not null and not teacher_allowed('guardian_cpf_view', false) then
    if tg_op = 'INSERT' then
      new.cpf := null;
    else
      new.cpf := old.cpf;
    end if;
  end if;
  return new;
end $$;

create trigger protect_guardian_cpf before insert or update on guardians
  for each row execute function protect_guardian_cpf();
