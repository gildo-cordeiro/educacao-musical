\set ON_ERROR_STOP 1

insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-000000000001', 'owner@test', now()),
  ('00000000-0000-0000-0000-000000000002', 'ana@test', now()),
  ('00000000-0000-0000-0000-000000000003', 'beto@test', null);

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';

do $$
declare
  v_ana bigint := save_teacher(null, 'Ana', null, null, 50, true, null, 'ana@test');
  v_beto bigint := save_teacher(null, 'Beto', null, null, 50, true, null, null);
  r record;
begin
  select * into r from check_teacher_invite(v_beto, 'new@test');
  assert r.teacher_name = 'Beto' and r.current_profile_id is null, 'returns the teacher to invite';

  begin
    perform check_teacher_invite(v_beto, ' ANA@test ');
    raise exception 'expected e-mail of another teacher to fail';
  exception when raise_exception then
    if sqlerrm not like 'O e-mail ANA@test já está ligado a outro professor.' then raise; end if;
  end;

  select * into r from check_teacher_invite(v_ana, 'ana@test');
  assert r.current_profile_id = '00000000-0000-0000-0000-000000000002', 're-inviting the same teacher is fine';

  begin
    perform check_teacher_invite(-1, 'x@test');
    raise exception 'expected unknown teacher to fail';
  exception when raise_exception then
    if sqlerrm <> 'Professor não encontrado' then raise; end if;
  end;

  perform link_teacher_login(v_beto, 'beto@test');
  assert (select invite_pending from teacher_emails() where teacher_id = v_beto), 'unconfirmed login is pending';
  assert not (select invite_pending from teacher_emails() where teacher_id = v_ana), 'confirmed login is not pending';
end $$;

set request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';

do $$
begin
  begin
    perform check_teacher_invite(1, 'x@test');
    raise exception 'expected teacher to be blocked';
  exception when raise_exception then
    if sqlerrm <> 'Só o dono pode convidar professores' then raise; end if;
  end;
end $$;

reset role;
reset request.jwt.claim.sub;

do $$
begin
  begin
    perform check_teacher_invite(1, 'x@test');
    raise exception 'expected a call without a login to be blocked';
  exception when raise_exception then
    if sqlerrm <> 'Só o dono pode convidar professores' then raise; end if;
  end;
end $$;

\echo 'teacher_invites_test: OK'
