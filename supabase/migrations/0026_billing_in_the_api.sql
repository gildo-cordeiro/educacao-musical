drop function record_payment(bigint, date, payment_method, numeric);
drop function undo_payment(bigint);
drop function mark_payouts_paid(bigint[], date);
drop function undo_payout_payment(bigint);
