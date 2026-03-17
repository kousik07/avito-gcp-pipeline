# ══════════════════════════════════════════════════════════════════════════════
# IAM — principle of least privilege for each service account
# ══════════════════════════════════════════════════════════════════════════════

data "google_project" "project" {}

# ── Wait for GCP internal service agents to be fully provisioned ───────────
resource "time_sleep" "wait_for_service_accounts" {
  create_duration = "120s"
  depends_on = [
    google_project_service.apis,
    google_pubsub_topic.gold_events,
    google_storage_bucket.source,
    google_cloud_run_v2_service.transformer,
  ]
}

# ── Cloud Run SA: read files from GCS ──────────────────────────────────────
resource "google_project_iam_member" "cr_gcs_reader" {
  project = var.project_id
  role    = "roles/storage.objectViewer"
  member  = "serviceAccount:${google_service_account.cloud_run_sa.email}"
}

# ── Cloud Run SA: publish messages to Pub/Sub ──────────────────────────────
resource "google_project_iam_member" "cr_pubsub_publisher" {
  project = var.project_id
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_service_account.cloud_run_sa.email}"
}

# ── Eventarc SA: invoke the Cloud Run service ──────────────────────────────
resource "google_project_iam_member" "eventarc_invoker" {
  project = var.project_id
  role    = "roles/run.invoker"
  member  = "serviceAccount:${google_service_account.eventarc_sa.email}"
}

# ── Eventarc SA: receive events ────────────────────────────────────────────
resource "google_project_iam_member" "eventarc_event_receiver" {
  project = var.project_id
  role    = "roles/eventarc.eventReceiver"
  member  = "serviceAccount:${google_service_account.eventarc_sa.email}"
}

# ── Eventarc internal service agent ────────────────────────────────────────
resource "google_project_iam_member" "eventarc_service_agent" {
  project = var.project_id
  role    = "roles/eventarc.serviceAgent"
  member  = "serviceAccount:service-${data.google_project.project.number}@gcp-sa-eventarc.iam.gserviceaccount.com"
  depends_on = [time_sleep.wait_for_service_accounts]
}

# ── Pub/Sub SA: write into BigQuery ────────────────────────────────────────
resource "google_project_iam_member" "pubsub_bq_editor" {
  project = var.project_id
  role    = "roles/bigquery.dataEditor"
  member  = "serviceAccount:service-${data.google_project.project.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
  depends_on = [time_sleep.wait_for_service_accounts]
}

resource "google_project_iam_member" "pubsub_metadata_viewer" {
  project = var.project_id
  role    = "roles/bigquery.metadataViewer"
  member  = "serviceAccount:service-${data.google_project.project.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
  depends_on = [time_sleep.wait_for_service_accounts]
}

# ── GCS service agent: publish to Eventarc's internal Pub/Sub topic ────────
# GCP provisions this SA when the GCS bucket is first created.
# It needs pubsub.publisher so GCS can send bucket notifications to Eventarc.
resource "google_project_iam_member" "gcs_pubsub_publisher" {
  project = var.project_id
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:service-${data.google_project.project.number}@gs-project-accounts.iam.gserviceaccount.com"
  depends_on = [
    time_sleep.wait_for_service_accounts,
    google_storage_bucket.source,
  ]
}
