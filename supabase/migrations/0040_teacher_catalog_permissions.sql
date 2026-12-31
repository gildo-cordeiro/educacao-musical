create policy teacher_insert_catalog on instruments for insert to authenticated
  with check (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  );

create policy teacher_update_catalog on instruments for update to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  )
  with check (school_id = (select current_school_id()));

create policy teacher_delete_catalog on instruments for delete to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  );

create policy teacher_insert_catalog on rooms for insert to authenticated
  with check (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  );

create policy teacher_update_catalog on rooms for update to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  )
  with check (school_id = (select current_school_id()));

create policy teacher_delete_catalog on rooms for delete to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  );

create policy teacher_insert_catalog on plans for insert to authenticated
  with check (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  );

create policy teacher_update_catalog on plans for update to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  )
  with check (school_id = (select current_school_id()));

create policy teacher_delete_catalog on plans for delete to authenticated
  using (
    school_id = (select current_school_id()) and (select my_teacher_id()) is not null
    and (select teacher_allowed('catalog_manage', false))
  );
