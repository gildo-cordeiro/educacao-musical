alter table enrollments add constraint enrollments_monthly_fee_positive check (monthly_fee > 0);
