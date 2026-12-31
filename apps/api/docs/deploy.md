# API deploy (Google Cloud Run)

The API (`apps/api/`) runs on Google Cloud Run in São Paulo (`southamerica-east1`). Why: [ADR 0036](../../../docs/adr/0036-api-on-cloud-run-in-sao-paulo.md).

| What | Value |
|------|-------|
| Service | `music-school-api` |
| URL | Shown by **Cloud Run > music-school-api** and in the summary of each deploy run. The app's copy is in `apps/mobile/config.example.json`, `android-apk.yml` and `deploy.yml`; if the address changes (e.g. a new project), update all three. |
| Deploys | The `api` job of [.github/workflows/deploy.yml](../../../.github/workflows/deploy.yml), on every merge into `main` that changes `apps/api/` (but not only its README or `docs/`) or the deploy workflow, after the migrations of the same merge, or by hand: **Actions > Deploy > Run workflow**, target `api` |
| Image | Native (GraalVM), built from [Dockerfile](../Dockerfile), kept in Artifact Registry under the commit's SHA |
| Scale | 0 to 2 instances, 512 MiB, 1 CPU. With no requests nothing runs. |

Until the one-time setup below is done, the deploy workflow does nothing and says so in its summary.

## How a deploy works

1. GitHub Actions signs in to Google Cloud with Workload Identity Federation: no key file is stored anywhere.
   Only workflows from `main` of this repository can sign in.
2. It builds the native image, pushes it to Artifact Registry and deploys it as a new Cloud Run revision.
3. The new revision starts with no traffic, under the tag `candidate`, which has its own address. The workflow checks it
   there: health must answer `{"status":"UP"}` and `GET /profile` without a token must answer 401.
4. Only if both pass does it send all traffic to the new revision. If a check fails, or the revision doesn't start,
   the run fails and the revision that was serving keeps serving.

The checks don't touch the database or use a token, so a wrong database secret, or a problem checking tokens,
shows only on the first request with a token. Check the app after a deploy that changes either.
On the very first deploy there is no earlier revision, so the new one gets the traffic from the start.

Pull requests that change the native build (`Dockerfile`, the Gradle files, `META-INF/native-image/` or `api.yml`)
build the native image and run the same two checks (**API checks > native-image**), so a deploy rarely meets a build
problem for the first time. That build uses GraalVM's quick mode (`-Ob`, `-PquickBuild`): faster to build, and it only
proves the image compiles and starts. Pull requests that change only code skip it, since the JVM tests already run in
**API checks > build**; an error that shows only in the native image then appears on the deploy after the merge.
The deploy itself always builds the fully optimized image.

The image build reuses Docker layers between runs through the GitHub Actions cache (`type=gha`), so the dependencies
and the base image aren't downloaded again; the native compilation runs again whenever the code changes.

## Rollback

In **Cloud Run > music-school-api > Revisions**, pick the previous revision and **Manage traffic** to send it 100%.
Or in Cloud Shell:

```
gcloud run revisions list --service music-school-api --region southamerica-east1
gcloud run services update-traffic music-school-api --region southamerica-east1 --to-revisions <revision>=100
```

The next deploy that passes its checks sends all traffic to its new revision again.

## One-time setup

Done once, by Gildo, in the Google Cloud console and Cloud Shell.

### 1. Project, billing and budget alert

1. Create a project in the [console](https://console.cloud.google.com/projectcreate) and note its **project ID**.
2. Link a billing account (**Billing > Link a billing account**). Cloud Run's free tier covers a small school,
   but billing must be on.
3. **Billing > Budgets & alerts > Create budget**: scope this project, a small monthly amount (for example R$ 20),
   alerts at 50%, 90% and 100%. Google e-mails the billing admins when a threshold is crossed; it doesn't stop the service.

### 2. Services, image registry and accounts

Run steps 2 to 5 in the same Cloud Shell session, with the project ID filled in. If Cloud Shell restarts,
set the variables (`PROJECT_ID`, `REGION`, `GITHUB_REPO`, `DEPLOYER`) again before going on.

```
PROJECT_ID=<project-id>
REGION=southamerica-east1
GITHUB_REPO=gildo-cordeiro/educacao-musical
gcloud config set project $PROJECT_ID

gcloud services enable run.googleapis.com artifactregistry.googleapis.com secretmanager.googleapis.com \
  iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com cloudresourcemanager.googleapis.com

gcloud artifacts repositories create api --repository-format docker --location $REGION

cat > cleanup.json <<'POLICY'
[
  {"name": "keep-recent", "action": {"type": "Keep"}, "mostRecentVersions": {"keepCount": 5}},
  {"name": "delete-older", "action": {"type": "Delete"}, "condition": {"tagState": "any"}}
]
POLICY
gcloud artifacts repositories set-cleanup-policies api --location $REGION --policy cleanup.json --no-dry-run

gcloud iam service-accounts create api-runtime --display-name "Music school API"
gcloud iam service-accounts create api-deploy --display-name "Music school API deploys"
```

The cleanup policy keeps the five newest images, enough to roll back, and deletes older ones so storage stays in the free tier.
`api-runtime` is the identity the API runs as; `api-deploy` is the one GitHub Actions uses.

### 3. Database secrets

The same values as in [README.md](../README.md#running-it-against-supabase): the pooler URL with
`?prepareThreshold=0`, the user `postgres.<project-ref>` and the database password. Each `read` waits for you to
paste the value and press Enter; the password isn't shown and doesn't go into the shell history.

```
read -r DB_URL && printf '%s' "$DB_URL" | gcloud secrets create api-database-url --data-file -
read -r DB_USER && printf '%s' "$DB_USER" | gcloud secrets create api-database-user --data-file -
read -rs DB_PASSWORD && printf '%s' "$DB_PASSWORD" | gcloud secrets create api-database-password --data-file -

for s in api-database-url api-database-user api-database-password; do
  gcloud secrets add-iam-policy-binding $s \
    --member serviceAccount:api-runtime@$PROJECT_ID.iam.gserviceaccount.com \
    --role roles/secretmanager.secretAccessor
done
```

To change one later: `read -rs VALUE && printf '%s' "$VALUE" | gcloud secrets versions add <secret> --data-file -`,
then run the deploy workflow by hand so a new revision reads it.

### 4. What the deploy account may do

```
DEPLOYER=api-deploy@$PROJECT_ID.iam.gserviceaccount.com

gcloud projects add-iam-policy-binding $PROJECT_ID --member serviceAccount:$DEPLOYER --role roles/run.admin
gcloud artifacts repositories add-iam-policy-binding api --location $REGION \
  --member serviceAccount:$DEPLOYER --role roles/artifactregistry.writer
gcloud iam service-accounts add-iam-policy-binding api-runtime@$PROJECT_ID.iam.gserviceaccount.com \
  --member serviceAccount:$DEPLOYER --role roles/iam.serviceAccountUser
```

`run.admin` lets it deploy and open the service to the internet (the API checks tokens itself, ADR 0033).

### 5. Sign-in from GitHub (Workload Identity Federation)

```
PROJECT_NUMBER=$(gcloud projects describe $PROJECT_ID --format 'value(projectNumber)')

gcloud iam workload-identity-pools create github --location global --display-name GitHub
gcloud iam workload-identity-pools providers create-oidc music-school-app --location global \
  --workload-identity-pool github --issuer-uri https://token.actions.githubusercontent.com \
  --attribute-mapping "google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
  --attribute-condition "assertion.repository=='$GITHUB_REPO' && assertion.ref=='refs/heads/main'"

gcloud iam service-accounts add-iam-policy-binding $DEPLOYER --role roles/iam.workloadIdentityUser \
  --member "principalSet://iam.googleapis.com/projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/github/attribute.repository/$GITHUB_REPO"

echo "GCP_WORKLOAD_IDENTITY_PROVIDER=projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/github/providers/music-school-app"
echo "GCP_DEPLOY_SERVICE_ACCOUNT=$DEPLOYER"
```

### 6. GitHub secrets

In the repository, **Settings > Secrets and variables > Actions > New repository secret**:

| Secret | Value |
|--------|-------|
| `GCP_PROJECT_ID` | The project ID |
| `GCP_WORKLOAD_IDENTITY_PROVIDER` | The first line printed by step 5 |
| `GCP_DEPLOY_SERVICE_ACCOUNT` | The second line printed by step 5 |
| `API_JOBS_TOKEN` | The daily summary's token, made in step 8 (add it then) |

Then **Actions > Deploy > Run workflow** on `main`, target `api`. The run's summary shows the service URL.

### 7. Before the app uses it

The API accepts only tokens signed with asymmetric keys (ADR 0033). In the Supabase dashboard,
**Settings > JWT Keys** must show ES256 or RS256 as the current key. Without it, every request with a token gets 401.

### 8. Secrets for teacher invites and the daily summary

Two more secrets, read by the API when they exist (the deploy warns and goes on without them; the invite then answers 503
and `POST /jobs/daily-summary` answers 503). Made like the database ones in step 3:

```
read -rs KEY && printf '%s' "$KEY" | gcloud secrets create api-supabase-secret-key --data-file -
openssl rand -hex 32 | tr -d '\n' | gcloud secrets create api-jobs-token --data-file -
gcloud secrets versions access latest --secret api-jobs-token

for s in api-supabase-secret-key api-jobs-token; do
  gcloud secrets add-iam-policy-binding $s \
    --member serviceAccount:api-runtime@$PROJECT_ID.iam.gserviceaccount.com --role roles/secretmanager.secretAccessor
done
gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member serviceAccount:api-deploy@$PROJECT_ID.iam.gserviceaccount.com --role roles/secretmanager.viewer
```

- `api-supabase-secret-key`: the Supabase secret key (**Settings > API Keys > Secret keys**, `sb_secret_...`). It creates
  and changes teacher logins. It never leaves the API.
- `api-jobs-token`: a random value that proves a call to `/jobs/*` comes from our scheduler. The `gcloud secrets versions access`
  line prints it once: add the same value as the GitHub secret `API_JOBS_TOKEN` (step 6's table), which the **Daily summary**
  workflow sends.
- `secretmanager.viewer` lets the deploy check which secrets exist.

Then run **API deploy** by hand so a new revision reads them.

### 9. E-mail for password recovery (Brevo)

The API sends the new-password link and the e-mail confirmation links through Brevo's HTTP API ([ADR 0072](../../../docs/adr/0072-password-recovery-by-e-mail-link.md)).
Without the key or the sender the deploy warns (a `::warning::` note in the run) and goes on; the key is seen only after step 8's `secretmanager.viewer` is granted. Asking for a new password still answers the same way but no e-mail leaves,
and changing an e-mail answers 503 with a plain message.

1. In Brevo (free plan), **Senders, Domains & Dedicated IPs > Senders**: add the e-mail address the school will send from and open the
   confirmation e-mail Brevo sends to it. A Gmail address works to start, but its messages may land in the spam folder; a school domain
   with the DNS records Brevo shows is better later.
2. **SMTP & API > API Keys > Generate a new API key** (not an SMTP key). Store it without ever pasting it in a chat or a file:

```
read -rs KEY && printf '%s' "$KEY" | gcloud secrets create api-brevo-api-key --data-file -
gcloud secrets add-iam-policy-binding api-brevo-api-key \
  --member serviceAccount:api-runtime@$PROJECT_ID.iam.gserviceaccount.com --role roles/secretmanager.secretAccessor
```

3. In the repository, **Settings > Secrets and variables > Actions > Variables**: add `BREVO_SENDER_EMAIL` with the verified address.
   `BREVO_SENDER_NAME` is not mapped either: the name is "Educação Musical".
4. The link in the e-mail opens `SITE_URL`. The deploy doesn't set it, so the default `https://educacao-musical.pages.dev` is used. If the site moves, add `SITE_URL` to the `--set-env-vars` line of `.github/workflows/deploy.yml`: variables set by hand in Cloud Run are replaced at each deploy.
5. Run **API deploy** by hand so a new revision reads them. The free plan sends 300 e-mails a day; confirm the limit in the Brevo panel.

Check the sender once: **Esqueci a senha** with an e-mail that has a login, and open the message (look in the spam folder too).

## If Cloud Run stops being a fit

Plan B is Fly.io in São Paulo (`gru`), with the same image ([ADR 0036](../../../docs/adr/0036-api-on-cloud-run-in-sao-paulo.md)).
