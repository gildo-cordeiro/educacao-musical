-- The owner now edits instruments, rooms and plans in the app (issue #17).
-- Names are unique ignoring case and spaces, so "sala 1 " can't sit next to "Sala 1".
alter table instruments drop constraint instruments_name_key;
alter table rooms       drop constraint rooms_name_key;
alter table plans       drop constraint plans_name_key;

create unique index instruments_name_unique on instruments (lower(btrim(name)));
create unique index rooms_name_unique       on rooms       (lower(btrim(name)));
create unique index plans_name_unique       on plans       (lower(btrim(name)));

alter table instruments add constraint instruments_name_not_blank check (btrim(name) <> '');
alter table rooms       add constraint rooms_name_not_blank       check (btrim(name) <> '');
alter table plans       add constraint plans_name_not_blank       check (btrim(name) <> '');
alter table plans       add constraint plans_prices_positive      check (drums_price > 0 and standard_price > 0);
