drop function save_enrollment(bigint, bigint, bigint, bigint, bigint, numeric, date, int, enrollment_status, bigint[]);
drop function generate_lessons(date);

drop trigger trg_check_enrollment_slot on enrollment_slots;
drop trigger trg_check_slot_change on slots;
drop trigger trg_check_enrollment_change on enrollments;
drop trigger trg_reset_upcoming_lessons on slots;
drop trigger clear_untouched_lessons_of_slot on slots;

drop function check_enrollment_slot();
drop function check_slot_change();
drop function check_enrollment_change();
drop function reset_upcoming_lessons();
drop function clear_untouched_lessons_of_slot();
drop function check_slot_for_enrollment(bigint, enrollments);
drop function slot_taken(bigint, bigint);
drop function slot_label(slots);
