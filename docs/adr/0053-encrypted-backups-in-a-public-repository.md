# 0053. Encrypted backups in a public repository

- Status: Proposed
- Date: 2026-12-30

## Context

The weekly backup (ADR 0026, which this ADR changes) saved `roles.sql`, `schema.sql` and `data.sql` as a GitHub Actions artifact. They hold
names, phones and password hashes. In a private repository only collaborators could download artifacts. The repository
became public on 2026-12-30, and in a public repository any GitHub account can download them. The three plain-text
artifacts that existed then were deleted by Gildo the same day, a few minutes after the change; they may have been
downloaded in that window. The APK release and the school owner's phone number in migration 0025 are public too, and
Gildo accepted the phones in the history.

## Decision

- The workflow encrypts the three files with age (`tar | age -r <public key>`) and uploads only `backup.tar.gz.age`.
  The plain files are removed before the upload.
- The public key is the Actions Variable `BACKUP_AGE_PUBLIC_KEY`, as in the Spendly repository's ADR 0074; the private
  key stays with Gildo, outside the repository ([production.md](../production.md#one-time-setup-of-the-key)).
- The workflow fails when the key is missing, so a backup is never uploaded in plain text.
- The Supabase CLI writes the three files on the runner's temporary disk, where they live for seconds and are never
  uploaded; unlike Spendly's `pg_dump | age` pipe, the plain text is briefly on that disk.

## Consequences

- A leaked artifact is useless without the private key. Losing the private key means losing the ability to restore from
  these backups, so it is kept in two places.
- Restoring takes one more step (`age -d`).
- age is installed from the runner's package repository on every run, a few seconds.
