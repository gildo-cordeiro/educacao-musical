create policy teacher_read_own_enrollments on enrollments for select to authenticated
  using (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and ((select teacher_allowed('enrollments_manage', false)) or (select teacher_allowed('enrollments_end_delete', false))
         or (select teacher_allowed('enrollment_fee_view', false)))
  );
create policy teacher_manage_own_enrollments_insert on enrollments for insert to authenticated
  with check (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and (select teacher_allowed('enrollments_manage', false))
  );
create policy teacher_manage_own_enrollments_update on enrollments for update to authenticated
  using (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and ((select teacher_allowed('enrollments_manage', false)) or (select teacher_allowed('enrollments_end_delete', false)))
  )
  with check (school_id = (select current_school_id()) and teacher_id = (select my_teacher_id()));
create policy teacher_delete_own_enrollments on enrollments for delete to authenticated
  using (
    school_id = (select current_school_id()) and teacher_id = (select my_teacher_id())
    and (select teacher_allowed('enrollments_end_delete', false))
  );

create policy teacher_manage_own_enrollment_slots_insert on enrollment_slots for insert to authenticated
  with check (
    (select teacher_allowed('enrollments_manage', false)) and is_my_slot(slot_id)
    and exists (select 1 from enrollments e where e.id = enrollment_slots.enrollment_id and e.teacher_id = (select my_teacher_id()))
  );
create policy teacher_manage_own_enrollment_slots_delete on enrollment_slots for delete to authenticated
  using (
    ((select teacher_allowed('enrollments_manage', false)) or (select teacher_allowed('enrollments_end_delete', false)))
    and is_my_slot(slot_id)
  );

create policy teacher_lock_own_slots on slots for update to authenticated
  using (
    teacher_id = (select my_teacher_id())
    and ((select teacher_allowed('enrollments_manage', false)) or (select teacher_allowed('enrollments_end_delete', false)))
  )
  with check (teacher_id = (select my_teacher_id()));

create or replace function keep_slot_for_teachers() returns trigger
language plpgsql set search_path = public as $$
begin
  if my_teacher_id() is not null
     and (new.teacher_id, new.room_id, new.weekday, new.start_time, new.duration_min, new.kind, new.capacity, new.active)
         is distinct from (old.teacher_id, old.room_id, old.weekday, old.start_time, old.duration_min, old.kind, old.capacity, old.active) then
    raise exception 'Só o administrador muda os horários.';
  end if;
  return new;
end $$;

create trigger keep_slot_for_teachers before update on slots
  for each row execute function keep_slot_for_teachers();

create or replace function student_booked_spans(p_student bigint, p_weekday integer, p_except bigint)
returns table (start_time time, duration_min smallint)
language sql stable security definer set search_path = public as $$
  select x.start_time, x.duration_min
    from enrollment_slots es
    join enrollments o on o.id = es.enrollment_id
    join slots x on x.id = es.slot_id
   where o.student_id = p_student and o.school_id = current_school_id() and o.status = 'active' and o.id <> p_except
     and x.weekday = p_weekday
     and (is_owner() or (my_teacher_id() is not null and teacher_allowed('enrollments_manage', false)));
$$;

revoke execute on function student_booked_spans(bigint, integer, bigint) from public, anon;
grant execute on function student_booked_spans(bigint, integer, bigint) to authenticated;

create policy teacher_read_students_of_own_enrollments on students for select to authenticated
  using (
    school_id = (select current_school_id())
    and ((select teacher_allowed('enrollments_manage', false)) or (select teacher_allowed('enrollments_end_delete', false)))
    and exists (select 1 from enrollments e where e.student_id = students.id and e.teacher_id = (select my_teacher_id()))
  );

create or replace function block_enrollment_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from invoices i where i.enrollment_id = old.id
              and (i.status = 'paid' or exists (select 1 from payouts p where p.invoice_id = i.id))) then
    raise exception 'Esta matrícula tem mensalidade paga e não pode ser excluída. Encerre a matrícula.';
  end if;
  return old;
end $$;

create or replace function protect_enrollment_for_teachers() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if my_teacher_id() is null then
    return new;
  end if;
  if tg_op = 'INSERT' then
    if new.status = 'ended' and not teacher_allowed('enrollments_end_delete', false) then
      raise exception 'O administrador não liberou isso para o seu perfil.';
    end if;
    if not teacher_allowed('enrollment_fee_view', false) then
      select case i.price_tier when 'drums' then p.drums_price else p.standard_price end into new.monthly_fee
        from plans p, instruments i where p.id = new.plan_id and i.id = new.instrument_id;
    end if;
    return new;
  end if;
  if not teacher_allowed('enrollment_fee_view', false) then
    new.monthly_fee := old.monthly_fee;
  end if;
  if new.status is distinct from old.status and not teacher_allowed('enrollments_end_delete', false) then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  if (new.student_id, new.instrument_id, new.teacher_id, new.plan_id, new.start_date, new.due_day)
     is distinct from (old.student_id, old.instrument_id, old.teacher_id, old.plan_id, old.start_date, old.due_day)
     and not teacher_allowed('enrollments_manage', false) then
    raise exception 'O administrador não liberou isso para o seu perfil.';
  end if;
  return new;
end $$;

create trigger protect_enrollment_for_teachers before insert or update on enrollments
  for each row execute function protect_enrollment_for_teachers();
