# Cloud Run Job — permissions model

Permissions come from **four** places. Getting them wrong is the usual cause of
failed builds/deploys, so this is the single record of what lives where. Based on
the working setup in `entur/dataproduct-paxcount-dataform`.

## 1. Granted by THIS module (Terraform)

| Grant | Resource | Role |
|-------|----------|------|
| Job SA reads each consumed secret | `google_secret_manager_secret_iam_member.secret_accessor` | `roles/secretmanager.secretAccessor` |
| Job SA executes the job | `google_cloud_run_v2_job_iam_member.invoker` | `roles/run.invoker` |

## 2. Granted in the CONSUMER repo's Terraform (CI service account)

The CI service account that builds the image and runs `gcloud run jobs deploy`
needs project-level roles. These belong in the **consumer** repo's `iam.tf`
(the module doesn't know the CI SA):

```
roles/artifactregistry.writer              # push images
roles/cloudbuild.builds.editor             # submit builds
roles/run.developer                        # gcloud run jobs deploy
roles/storage.admin                        # cloud build staging/log bucket
roles/serviceusage.serviceUsageConsumer    # use enabled APIs
roles/iam.serviceAccountUser               # act as the Cloud Build / job SA

# Default Cloud Build SA needs the builder role:
#   <project_number>@cloudbuild.gserviceaccount.com -> roles/cloudbuild.builds.builder
```

Enable APIs in the consumer repo: `run.googleapis.com`,
`cloudscheduler.googleapis.com`, `artifactregistry.googleapis.com`,
`cloudbuild.googleapis.com`, `secretmanager.googleapis.com`.

## 3. Granted by the GitHub workflow / Entur platform

The CI **identity itself** comes from the `.entur` GitHub manifest
(`kind: GitHubActions`), producing the `CI_SERVICE_ACCOUNT` and
`CI_WORKLOAD_IDENTITY_PROVIDER` repo variables consumed by
`google-github-actions/auth` in `cloud-run-job-deploy.yml`. Nothing to grant by
hand — just ensure the manifest lists the right environments.

## 4. Granted DIRECTLY via gcloud CLI (out-of-band) — TRACK THESE

Cross-project IAM (the CI SA cannot grant IAM in **other** projects). Not in
Terraform state, so they will not show in `plan` and must be re-applied manually
if the SA or target project changes. Record every grant.

```bash
# Example: cross-project BigQuery access for the job's service account.
SA="<job-service-account-email>"
for ROLE in roles/bigquery.dataViewer roles/bigquery.jobUser; do
  gcloud projects add-iam-policy-binding <TARGET_PROJECT> \
    --member="serviceAccount:${SA}" --role="${ROLE}"
done
```

| Date | Service account | Target project | Role(s) | Applied by |
|------|-----------------|----------------|---------|------------|
|      |                 |                |         |            |
