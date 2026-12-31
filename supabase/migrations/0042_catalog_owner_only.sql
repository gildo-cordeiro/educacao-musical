drop policy teacher_insert_catalog on instruments;
drop policy teacher_update_catalog on instruments;
drop policy teacher_delete_catalog on instruments;
drop policy teacher_insert_catalog on rooms;
drop policy teacher_update_catalog on rooms;
drop policy teacher_delete_catalog on rooms;
drop policy teacher_insert_catalog on plans;
drop policy teacher_update_catalog on plans;
drop policy teacher_delete_catalog on plans;

delete from teacher_permissions where permission = 'catalog_manage';
