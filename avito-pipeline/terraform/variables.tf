variable "project_id" {
  description = "Your GCP project ID"
  type        = string
}

variable "region" {
  description = "GCP region for all resources"
  type        = string
  default     = "us-central1"
}

variable "source_bucket_name" {
  description = "GCS bucket where TSV files are uploaded"
  type        = string
}

variable "bq_dataset_id" {
  description = "BigQuery dataset ID"
  type        = string
  default     = "avito_pipeline"
}

variable "bq_table_id" {
  description = "BigQuery table ID for gold output"
  type        = string
  default     = "category_ads_count"
}

variable "pubsub_topic_id" {
  description = "Pub/Sub topic ID"
  type        = string
  default     = "avito-gold-events"
}

variable "cloud_run_service_name" {
  description = "Cloud Run service name"
  type        = string
  default     = "avito-transformer"
}

variable "docker_image" {
  description = "Full Docker image path in Artifact Registry"
  type        = string
}
