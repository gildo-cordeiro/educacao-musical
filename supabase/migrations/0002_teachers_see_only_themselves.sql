-- Teachers must not see each other's Pix key or payout percentage.
drop policy teacher_read_teachers on teachers;
create policy teacher_read_self on teachers for select to authenticated using (id = my_teacher_id());
