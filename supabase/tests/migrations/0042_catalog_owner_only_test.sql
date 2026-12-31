\set ON_ERROR_STOP 1

insert into teacher_permissions (school_id, permission, enabled)
  select id, 'catalog_manage', true from schools order by id limit 1;
insert into teacher_permissions (school_id, permission, enabled)
  select id, 'leads_manage', true from schools order by id limit 1;

\ir ../../migrations/0042_catalog_owner_only.sql

do $$
begin
  assert not exists (select 1 from teacher_permissions where permission = 'catalog_manage'),
    'the old catalog switch is gone';
  assert exists (select 1 from teacher_permissions where permission = 'leads_manage'),
    'the other switches stay';
  assert not exists (select 1 from pg_policies where policyname like 'teacher\_%\_catalog'),
    'no teacher policy writes the catalog';
end $$;

\echo '0042_catalog_owner_only_test: OK'
