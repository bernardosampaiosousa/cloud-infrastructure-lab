# Controlled Cloud Run rollout

This is an operator procedure, not a live deployment record. The CI uses mocked
Terraform plans and local containers; no GCP resources are created.

## Preconditions

Use a dedicated disposable project, not a company project. Confirm the project
ID, region, billing, budget alerts, IAM and the state location before any apply.
Budget alerts are not a hard spending limit. Protect Terraform state and saved
plans; never commit them or service-account credentials.

Use Application Default Credentials with a narrowly authorized deployment
identity. Grant the intended test caller Cloud Run Invoker, not allUsers.
The runtime identity only needs access to its application secret.

## First deployment

From `infra/`, initialize Terraform with `terraform init -lockfile=readonly` and review the committed provider lock file.
Copy `terraform.tfvars.example` to an ignored local `terraform.tfvars` and replace the fictional project ID and region with the dedicated sandbox values. With
`deploy_service = false`, review a saved foundation plan before applying it.
This creates the registry, service account and secret metadata.

Build the application from `app/`, publish the image to the lab registry and
record its immutable digest. Add a synthetic configuration value as a secret
version outside Terraform; do not include the value in a plan or shell history.

Enable the service with the digest and numeric secret version. Leave
`stable_revision` empty and `candidate_percent = 0`. Optionally give the first
revision an explicit name through `candidate_revision`. Review a fresh plan,
apply only the reviewed plan, and verify the service before recording its
revision name as the stable revision. First deployment has no prior service to
protect, so its ready revision serves 100% of normal traffic.

## Subsequent release

Keep the previous immutable revision, image digest and secret version available.
Choose a new revision name, not one already used with different configuration.

Example local variables for a release (replace every placeholder):

```hcl
deploy_service     = true
stable_revision    = "cloud-lab-v1"
candidate_revision = "cloud-lab-v2"
candidate_percent  = 0
# image and secret_version: actual new digest and numeric version
```

1. Review a new Terraform plan. Confirm stable=100%, candidate=0%, and no
   unexpected deletes, IAM changes or resource replacements.
2. Apply only that plan after explicit approval. Check Cloud Run revision
   readiness and the actual traffic allocation, not just the Terraform exit code.
3. Obtain the tagged candidate URL from Cloud Run service status and use an
   authorized identity to request its /health and /ready endpoints. A tag is a
   direct URL even at 0% of normal traffic; it is not a security boundary.
4. Review logs and the application's expected behavior. Keep stable traffic
   unchanged if the candidate fails. For a successful candidate, review and
   apply a new plan with candidate_percent = 10, then 100 only after another
   acceptance check.
5. If a regression appears, review/apply candidate_percent = 0 with the same
   candidate and stable names to return normal traffic to the stable revision.
   Confirm observed traffic after the operation. This is traffic rollback,
   not rollback of database changes or other external side effects.

Terraform remains the source of truth. If an emergency operator changes traffic
outside Terraform, reconcile the configuration and refresh the plan before any
later apply. Do not accidentally target the latest revision during a rollback.

## Cleanup

After the exercise, review a separate cleanup plan. Service deletion protection
must be explicitly disabled in a reviewed change before destroying the service.
Remove any manually created IAM bindings and unused image/secret versions as
appropriate. Confirm the actual resources and billing afterward. Shared project
APIs are not disabled by this Terraform configuration.

References: [Cloud Run gradual rollouts](https://cloud.google.com/run/docs/rollouts-rollbacks-traffic-migration)
and [Cloud Run health checks](https://cloud.google.com/run/docs/configuring/healthchecks).
