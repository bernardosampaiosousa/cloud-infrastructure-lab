mock_provider "google" {}

variables {
  project_id = "cloud-lab-sandbox"
}

run "foundation_only" {
  command = plan

  assert {
    condition     = length(google_cloud_run_v2_service.app) == 0
    error_message = "The service must be opt-in."
  }
  assert {
    condition     = google_secret_manager_secret_iam_member.runtime.role == "roles/secretmanager.secretAccessor"
    error_message = "Runtime access must be scoped to the application secret."
  }
}

run "bounded_service" {
  command = plan
  variables {
    deploy_service = true
    image          = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  assert {
    condition     = google_cloud_run_v2_service.app[0].template[0].scaling[0].max_instance_count == 2
    error_message = "The lab should cap revision scaling."
  }
  assert {
    condition     = google_cloud_run_v2_service.app[0].deletion_protection
    error_message = "Keep deletion protection enabled."
  }
  assert {
    condition     = google_cloud_run_v2_service.app[0].template[0].containers[0].startup_probe[0].http_get[0].path == "/ready"
    error_message = "Startup must check application readiness."
  }
  assert {
    condition     = google_cloud_run_v2_service.app[0].template[0].containers[0].liveness_probe[0].http_get[0].path == "/health"
    error_message = "Liveness must check the process, not expose configuration."
  }
}

run "reject_mutable_image" {
  command = plan
  variables {
    deploy_service = true
    image          = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo:latest"
  }
  expect_failures = [google_cloud_run_v2_service.app[0]]
}


run "candidate_without_traffic" {
  command = plan
  variables {
    deploy_service     = true
    image              = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    stable_revision    = "cloud-lab-v1"
    candidate_revision = "cloud-lab-v2"
  }
  assert {
    condition     = one([for t in google_cloud_run_v2_service.app[0].traffic : t.percent if t.revision == "cloud-lab-v1"]) == 100
    error_message = "Stable revision must retain traffic during validation."
  }
  assert {
    condition     = one([for t in google_cloud_run_v2_service.app[0].traffic : t.percent if t.revision == "cloud-lab-v2" && t.tag == "candidate"]) == 0
    error_message = "Candidate must have a dedicated tag and zero initial traffic."
  }
}

run "gradual_rollout" {
  command = plan
  variables {
    deploy_service     = true
    image              = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    stable_revision    = "cloud-lab-v1"
    candidate_revision = "cloud-lab-v2"
    candidate_percent  = 10
  }
  assert {
    condition     = one([for t in google_cloud_run_v2_service.app[0].traffic : t.percent if t.revision == "cloud-lab-v1"]) == 90
    error_message = "Stable revision must retain 90 percent."
  }
  assert {
    condition     = one([for t in google_cloud_run_v2_service.app[0].traffic : t.percent if t.revision == "cloud-lab-v2"]) == 10
    error_message = "Candidate receives only the requested percentage."
  }
}

run "reject_same_revision" {
  command = plan
  variables {
    deploy_service     = true
    image              = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    stable_revision    = "cloud-lab-v1"
    candidate_revision = "cloud-lab-v1"
  }
  expect_failures = [google_cloud_run_v2_service.app[0]]
}

run "reject_invalid_percent" {
  command = plan
  variables {
    candidate_percent = 101
  }
  expect_failures = [var.candidate_percent]
}

run "reject_regex_in_project" {
  command = plan
  variables {
    project_id = "cloud-lab.*"
  }
  expect_failures = [var.project_id]
}

run "reject_regex_in_region" {
  command = plan
  variables {
    region = "us-central1.*"
  }
  expect_failures = [var.region]
}

run "reject_other_registry" {
  command = plan
  variables {
    deploy_service = true
    image          = "us-central1-docker.pkg.dev/another-project/cloud-lab/demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  expect_failures = [google_cloud_run_v2_service.app[0]]
}

run "reject_latest_secret" {
  command = plan
  variables {
    secret_version = "latest"
  }
  expect_failures = [var.secret_version]
}

run "pinned_secret_and_runtime_limits" {
  command = plan
  variables {
    deploy_service = true
    image          = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    secret_version = "3"
  }
  assert {
    condition     = one(one(one(google_cloud_run_v2_service.app[0].template[0].containers[0].env).value_source).secret_key_ref).version == "3"
    error_message = "The runtime must use the selected immutable secret version."
  }
  assert {
    condition     = google_cloud_run_v2_service.app[0].template[0].scaling[0].min_instance_count == 0
    error_message = "Keep idle scaling at zero."
  }
  assert {
    condition     = google_cloud_run_v2_service.app[0].template[0].max_instance_request_concurrency == 20
    error_message = "Keep the configured concurrency limit."
  }
}
