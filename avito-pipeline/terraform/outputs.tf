output "source_bucket_name" {
  description = "Upload your TSV files here"
  value       = google_storage_bucket.source.name
}

output "cloud_run_url" {
  description = "Cloud Run service URL"
  value       = google_cloud_run_v2_service.transformer.uri
}

output "pubsub_topic" {
  description = "Pub/Sub topic name"
  value       = google_pubsub_topic.gold_events.name
}

output "bigquery_table" {
  description = "Full BigQuery table path"
  value       = "${var.project_id}.${var.bq_dataset_id}.${var.bq_table_id}"
}

output "artifact_registry_repo" {
  description = "Docker image base path"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/avito-repo"
}
