-- Moving a single lesson (issue #174, ADR 0058): the day it leaves stays as a cancelled lesson of its slot
-- (so opening the day doesn't recreate it) and the new one is a lesson with no slot that points back to it.
alter table lessons add column moved_from_id bigint references lessons(id) on delete set null;

create index lessons_moved_from on lessons (moved_from_id) where moved_from_id is not null;
