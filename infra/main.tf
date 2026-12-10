locals {
  apis = toset([
    "artifactregistry.googleapis.com",
    "iam.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
  ])
}

# Leave shared project APIs enabled when removing the lab.
resource "google_project_service" "api" {
  for_each           = local.apis
  service            = each.key
  disable_on_destroy = false
}

resource "google_artifact_registry_repository" "images" {
  location      = var.region
  repository_id = "cloud-lab"
  format        = "DOCKER"
  depends_on    = [google_project_service.api]
}

resource "google_service_account" "runtime" {
  account_id   = "cloud-lab-runtime"
  display_name = "Cloud Lab runtime"
  depends_on   = [google_project_service.api]
}

resource "google_secret_manager_secret" "app" {
  secret_id = "cloud-lab-config"
  replication {
    auto {}
  }
  depends_on = [google_project_service.api]
}

# The runtime may read this secret, not all project secrets.
resource "google_secret_manager_secret_iam_member" "runtime" {
  secret_id = google_secret_manager_secret.app.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.runtime.email}"
}

# Create the service only after its image and secret version are available.
resource "google_cloud_run_v2_service" "app" {
  count               = var.deploy_service ? 1 : 0
  name                = "cloud-lab"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = true

  template {
    revision                         = var.candidate_revision == "" ? null : var.candidate_revision
    service_account                  = google_service_account.runtime.email
    timeout                          = "30s"
    max_instance_request_concurrency = 20
    # Scale to zero when idle; the instance limit is not a spending cap.
    scaling {
      min_instance_count = 0
      max_instance_count = 2
    }
    containers {
      image = var.image
      startup_probe {
        timeout_seconds   = 2
        period_seconds    = 5
        failure_threshold = 6
        http_get {
          path = "/ready"
          port = 8080
        }
      }
      liveness_probe {
        timeout_seconds   = 2
        period_seconds    = 10
        failure_threshold = 3
        http_get {
          path = "/health"
          port = 8080
        }
      }
      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle = true
      }
      env {
        name = "APP_CONFIG"
        # Reference the secret version without reading its value into Terraform state.
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.app.secret_id
            version = var.secret_version
          }
        }
      }
    }
  }

  # A first deployment has no previous revision. Subsequent rollouts pin both targets.
  dynamic "traffic" {
    for_each = var.stable_revision == "" ? [] : [var.stable_revision]
    content {
      type     = "TRAFFIC_TARGET_ALLOCATION_TYPE_REVISION"
      revision = traffic.value
      percent  = 100 - var.candidate_percent
    }
  }

  traffic {
    type     = var.stable_revision == "" ? "TRAFFIC_TARGET_ALLOCATION_TYPE_LATEST" : "TRAFFIC_TARGET_ALLOCATION_TYPE_REVISION"
    revision = var.stable_revision == "" ? null : var.candidate_revision
    percent  = var.stable_revision == "" ? 100 : var.candidate_percent
    tag      = var.stable_revision == "" ? null : "candidate"
  }

  # A digest identifies the same image even if a registry tag changes.
  lifecycle {
    precondition {
      condition = (
        var.stable_revision == ""
        ? var.candidate_percent == 0
        : var.candidate_revision != "" && var.stable_revision != var.candidate_revision
      )
      error_message = "A rollout requires distinct stable and candidate revisions; initial deployment cannot specify a traffic split."
    }
    precondition {
      condition = can(regex(
        "^${var.region}-docker\\.pkg\\.dev/${var.project_id}/cloud-lab/[a-z0-9_-]+@sha256:[a-f0-9]{64}$",
        var.image
      ))
      error_message = "Use a digest-pinned image from this lab's registry."
    }
  }
  depends_on = [google_secret_manager_secret_iam_member.runtime]
}
