# 0036. The API runs on Google Cloud Run in São Paulo, as a native image

- Status: Proposed
- Date: 2026-12-12

## Context

ADR 0033 left the API's hosting to issue #97. The school is small and its use is in working hours, so the API is idle
most of the day. The school is in Brazil and every request also goes to the Supabase database, so the API should be near both.
The budget is close to zero, and there is no one to look after servers.

Options considered: Google Cloud Run (pay per request, scales to zero, São Paulo region, free tier),
Fly.io (São Paulo region, small always-on machines, no free tier for new accounts), and a small virtual machine
(cheapest when busy, but patches, restarts and TLS are ours).

A JVM that scales to zero takes several seconds to start on the first request after a quiet period.

## Decision

- **Google Cloud Run, region `southamerica-east1` (São Paulo)**, from 0 to 2 instances, open to the internet:
  the API checks tokens itself (ADR 0033), so Cloud Run's own sign-in is not used.
- **A GraalVM native image** (Spring Boot AOT), built in a Docker image (`api/Dockerfile`) on a distroless base,
  so a cold start takes well under a second and the image is small.
- **Deploys by GitHub Actions** on merge into `main` (`.github/workflows/api-deploy.yml`), signed in with
  Workload Identity Federation limited to `main` of this repository: no service account key is stored.
  The database credentials are in Secret Manager, read by the API's own service account.
- **Pull requests build and start the same native image** (`native-image` job in `api.yml`), next to the JVM tests.
- **A new revision gets traffic only after it answers health and refuses a request without a token** at its own address.
- **A budget alert** on the project warns before costs grow.
- **Plan B is Fly.io in São Paulo** (`gru`), which runs the same image.

How to set it up, deploy and roll back: [apps/api/docs/deploy.md](../../apps/api/docs/deploy.md).

## Consequences

- With no requests it costs nothing, and cold starts are short enough that min instances can stay at 0.
- A native build takes several minutes and needs more memory than a JVM build; it runs in CI, not on every local build.
  Code that uses reflection Spring can't see at build time needs hints, and the PR's native job shows when it does.
- The JVM tests don't prove the native image works, so the native job's start check is the guard.
- Google Cloud is one more account to manage, with billing on. The budget alert warns, but doesn't stop spending.
- Rollback is a traffic switch to an earlier revision; the five newest images are kept for that.
