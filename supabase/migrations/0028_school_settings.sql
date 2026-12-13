alter table schools
  add column pix_key text,
  add column default_payout_percentage numeric(5,2) not null default 50;
