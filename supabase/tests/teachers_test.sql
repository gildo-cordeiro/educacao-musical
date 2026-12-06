\set ON_ERROR_STOP 1

insert into auth.users values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', null),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', null),
  ('00000000-0000-0000-0000-000000000003', 'beto@test', null);

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
begin
  begin
    perform save_teacher(null, 'Ana', null, 'pix-ana', 50, true, '{1}', 'nobody@test');
    raise exception 'expected unknown e-mail to fail';
  exception when raise_exception then
    if sqlerrm not like 'Nenhum login%' then raise; end if;
  end;
  assert (select count(*) from teachers) = 0, 'failed save must not leave a teacher behind';

  perform save_teacher(null, 'Ana', null, 'pix-ana', 50, true, '{1,2}', 'ana@test');
  perform save_teacher(null, 'Beto', null, 'pix-beto', 40, true, '{3}', 'beto@test');
  assert (select count(*) from teacher_instruments) = 3, 'instruments saved';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  assert (select count(*) from teachers) = 1, 'a teacher sees only their own row';
  assert not exists (select 1 from teachers where pix_key = 'pix-beto'), 'no other teacher''s Pix key';
  assert (select count(*) from teacher_emails()) = 0, 'teacher_emails is owner-only';
  begin
    perform save_teacher(null, 'X', null, null, 50, true, null, null);
    raise exception 'expected teacher to be blocked';
  exception when raise_exception then
    if sqlerrm not like 'Só o dono%' then raise; end if;
  end;
end $$;

\echo 'teachers_test: OK'
