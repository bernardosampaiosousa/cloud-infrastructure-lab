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
}

run "reject_mutable_image" {
  command = plan
  variables {
    deploy_service = true
    image          = "us-central1-docker.pkg.dev/cloud-lab-sandbox/cloud-lab/demo:latest"
  }
  expect_failures = [google_cloud_run_v2_service.app[0]]
}
