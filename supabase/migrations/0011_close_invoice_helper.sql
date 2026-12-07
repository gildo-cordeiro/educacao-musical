-- ensure_first_invoice is only meant for the enrollment triggers, but like every function it was
-- executable by anyone, so a teacher (or the publishable key alone) could insert invoices past RLS.
revoke execute on function ensure_first_invoice(enrollments) from public, anon, authenticated;
