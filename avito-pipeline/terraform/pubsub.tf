# ── Pub/Sub topic ──────────────────────────────────────────────────────────
resource "google_pubsub_topic" "gold_events" {
  name       = var.pubsub_topic_id
  depends_on = [google_project_service.apis]
}

# ── BigQuery sink subscription ─────────────────────────────────────────────
# Pub/Sub writes messages directly into BigQuery — no extra service needed
resource "google_pubsub_subscription" "bq_sink" {
  name  = "${var.pubsub_topic_id}-bq-sink"
  topic = google_pubsub_topic.gold_events.name

  bigquery_config {
    table            = "${var.project_id}.${var.bq_dataset_id}.${var.bq_table_id}"
    use_topic_schema = false
    write_metadata   = false
  }

  # Retry for up to 10 minutes before dead-lettering
  message_retention_duration = "600s"
  retain_acked_messages      = false

  depends_on = [
    google_bigquery_table.category_ads_count,
    google_project_iam_member.pubsub_bq_editor,
  ]
}
