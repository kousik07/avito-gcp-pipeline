# ── Service account that Eventarc uses to invoke Cloud Run ─────────────────
resource "google_service_account" "eventarc_sa" {
  account_id   = "avito-eventarc-sa"
  display_name = "Avito Eventarc Service Account"
}

# ── Eventarc trigger: fires when any file is finalised in source bucket ─────
resource "google_eventarc_trigger" "gcs_trigger" {
  name     = "avito-gcs-trigger"
  location = var.region

  matching_criteria {
    attribute = "type"
    value     = "google.cloud.storage.object.v1.finalized"
  }
  matching_criteria {
    attribute = "bucket"
    value     = google_storage_bucket.source.name
  }

  destination {
    cloud_run_service {
      service = google_cloud_run_v2_service.transformer.name
      region  = var.region
    }
  }

  service_account = google_service_account.eventarc_sa.email

  depends_on = [
    google_cloud_run_v2_service.transformer,
    google_project_iam_member.eventarc_invoker,
    google_project_iam_member.eventarc_event_receiver,
    google_project_iam_member.eventarc_service_agent,
    google_project_service.apis,
  ]
}
