# Cloud Infrastructure Lab

A small GCP infrastructure exercise: run a container with a dedicated identity, pin its image by digest, and inject one Secret Manager value without putting its contents into Terraform state. I separated infrastructure validation from deployment so a reviewer can run the checks without a cloud account.

## Architecture

```mermaid
flowchart LR
    CI[GitHub Actions] --> T[Terraform validation and mock plans]
    CI --> B[Local container smoke test]
    AR[Artifact Registry] --> CR[Cloud Run]
    SA[Dedicated runtime identity] --> CR
    SM[Secret Manager] --> CR
    U[Authorized caller] --> CR
```

The service requires Cloud Run IAM authorization by default: no public invoker binding is created. Existing project-level IAM grants can still affect access. Ingress accepts internet traffic subject to IAM. The runtime identity receives access to one application secret. There are no service-account key files, public deployment jobs or real project IDs in this repository.

## Validate without cloud credentials

Install Terraform 1.7+ and Docker. From the repository root:

```bash
cd infra
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform test
```

Mocked plan tests exercise the opt-in service, its scaling and concurrency limits, deletion protection, immutable image and secret-version rules, input validation, HTTP probes and controlled traffic allocation. The example `infra/terraform.tfvars.example` uses a fictional project and defaults to foundation only; copy it to an ignored local `terraform.tfvars` only for an intentional sandbox deployment. They do not contact Google Cloud or prove that an actual deployment will succeed. The provider is downloaded from the registry. Generate and review the provider lock file before a real deployment.

To try the application locally from the repository root:

```bash
docker build -t cloud-lab app
docker run --rm -p 127.0.0.1:8080:8080 -e APP_CONFIG=synthetic cloud-lab
```

`GET /health` checks liveness; `GET /ready` checks that a configuration value is present, without revealing it.

## Optional deployment design (not executed)

Use a dedicated disposable GCP project with billing and appropriate permissions. Review a real plan before applying anything. The foundation creates an Artifact Registry repository, secret metadata, runtime identity, and API enablement. Service creation is opt-in. An operator would push an image to the registry and add a secret version outside Terraform, then enable the service using the image digest and numeric secret version. Grant invoker access only to the intended caller. No apply commands run in CI.

Cloud Run scales to zero by default and the revision has a two-instance maximum. This is not a strict spending cap. Registry storage, secrets, networking and other resources may incur charges. The service has deletion protection; cleanup requires an explicit reviewed change. Foundation resources must also be cleaned up when no longer needed. APIs are deliberately not disabled on destroy. Do not use an existing company project for this lab.

## Controlled rollout (design and mocked validation)

The service uses HTTP startup checks on `/ready` and liveness checks on `/health`. A missing configuration value keeps a new container from passing startup. The CI container test also checks the unconfigured response.

For subsequent releases, set distinct named stable and candidate revisions and start with `candidate_percent = 0`. Terraform pins the stable revision at 100% and tags the new candidate for an authorized smoke test. Increase the percentage only after review, or return it to zero to roll back traffic. See [the operator runbook](docs/rollout.md). A first deployment has no stable revision and sends traffic to the latest ready revision.

This design follows the [Cloud Run gradual rollout documentation](https://cloud.google.com/run/docs/rollouts-rollbacks-traffic-migration). Mocked plans cannot verify actual IAM, resource availability, revision creation or traffic behavior.

## Boundaries

The workflow is validation and continuous integration, not automatic cloud delivery. Actual deployment, federated CI credentials, remote encrypted state, budget alerts, a live rollback exercise and cloud observability remain future extensions. Local state must not be committed. No live GCP deployment or cost claim has been verified.
