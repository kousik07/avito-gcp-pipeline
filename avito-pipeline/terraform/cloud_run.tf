# ── Artifact Registry: stores the Docker image ─────────────────────────────
resource "google_artifact_registry_repository" "repo" {
  location      = var.region
  repository_id = "avito-repo"
  format        = "DOCKER"
  depends_on    = [google_project_service.apis]
}

# ── Service account that Cloud Run runs as ─────────────────────────────────
resource "google_service_account" "cloud_run_sa" {
  account_id   = "avito-cloud-run-sa"
  display_name = "Avito Cloud Run Service Account"
}

# ── Cloud Run service ──────────────────────────────────────────────────────
resource "google_cloud_run_v2_service" "transformer" {
  name     = var.cloud_run_service_name
  location = var.region

  template {
    service_account = google_service_account.cloud_run_sa.email

    containers {
      image = var.docker_image

      env {
        name  = "PROJECT_ID"
        value = var.project_id
      }
      env {
        name  = "TOPIC_ID"
        value = var.pubsub_topic_id
      }
      env {
        name  = "BUCKET_NAME"
        value = var.source_bucket_name
      }

      resources {
        limits = {
          cpu    = "2"
          memory = "2Gi"
        }
      }
    }

    scaling {
      min_instance_count = 0
      max_instance_count = 3
    }

    timeout = "300s"
  }

  depends_on = [
    google_project_service.apis,
    google_artifact_registry_repository.repo,
  ]
}
