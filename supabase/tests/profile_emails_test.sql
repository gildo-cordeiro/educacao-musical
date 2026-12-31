\set ON_ERROR_STOP 1

insert into auth.users values ('00000000-0000-0000-0000-0000000000a0', 'admin@test', null);
insert into auth.users values ('00000000-0000-0000-0000-0000000000a1', 'rec@test', null);
insert into profile_emails (user_id, email) values ('00000000-0000-0000-0000-0000000000a1', 'rec@example.com');
insert into password_reset_tokens (user_id, purpose, email, token_hash, expires_at)
values ('00000000-0000-0000-0000-0000000000a1', 'reset', 'rec@example.com', 'hash-1', now() + interval '1 hour');

do $$
begin
  begin
    insert into profile_emails (user_id, email) values ('00000000-0000-0000-0000-0000000000a1', 'two@example.com');
    raise exception 'expected a second e-mail for the same login to fail';
  exception when unique_violation then null;
  end;
  begin
    update profile_emails set email = 'Upper@Example.com';
    raise exception 'expected an upper case e-mail to fail';
  exception when check_violation then null;
  end;
  begin
    insert into password_reset_tokens (user_id, purpose, email, token_hash, expires_at)
    values ('00000000-0000-0000-0000-0000000000a1', 'reset', 'rec@example.com', 'hash-1', now());
    raise exception 'expected a repeated token hash to fail';
  exception when unique_violation then null;
  end;
  begin
    insert into password_reset_tokens (user_id, purpose, email, token_hash, expires_at)
    values ('00000000-0000-0000-0000-0000000000a1', 'other', 'rec@example.com', 'hash-2', now());
    raise exception 'expected an unknown purpose to fail';
  exception when check_violation then null;
  end;
end $$;

set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
do $$
begin
  begin
    perform * from profile_emails;
    raise exception 'expected a logged-in user not to read recovery e-mails';
  exception when insufficient_privilege then null;
  end;
  begin
    perform * from password_reset_tokens;
    raise exception 'expected a logged-in user not to read reset links';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into profile_emails (user_id, email) values (auth.uid(), 'x@example.com');
    raise exception 'expected a logged-in user not to write recovery e-mails';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
set role anon;
do $$
begin
  begin
    perform * from password_reset_tokens;
    raise exception 'expected anon not to read reset links';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
delete from auth.users where id = '00000000-0000-0000-0000-0000000000a1';
do $$
begin
  assert (select count(*) from profile_emails) = 0, 'recovery e-mail goes with its login';
  assert (select count(*) from password_reset_tokens) = 0, 'reset links go with their login';
end $$;
