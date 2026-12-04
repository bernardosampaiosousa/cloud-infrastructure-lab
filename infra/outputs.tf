output "registry" {
  value = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}

output "service_url" {
  value = try(google_cloud_run_v2_service.app[0].uri, null)
}
