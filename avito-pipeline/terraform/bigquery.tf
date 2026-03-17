# ── BigQuery dataset ───────────────────────────────────────────────────────
resource "google_bigquery_dataset" "avito" {
  dataset_id = var.bq_dataset_id
  location   = "US"

  depends_on = [google_project_service.apis]
}

# ── Gold table: category_ads_count ─────────────────────────────────────────
# Schema includes a `data` BYTES column — required by Pub/Sub BigQuery sink.
# Pub/Sub writes the raw JSON message bytes into `data`.
# The other columns (CategoryID, ad_count etc.) are for future direct inserts
# or views built on top with SAFE_CONVERT_BYTES_TO_STRING(data).
resource "google_bigquery_table" "category_ads_count" {
  dataset_id          = google_bigquery_dataset.avito.dataset_id
  table_id            = var.bq_table_id
  deletion_protection = false

  schema = jsonencode([
    {
      name        = "data"
      type        = "BYTES"
      mode        = "NULLABLE"
      description = "Raw Pub/Sub message body (JSON encoded). Query with SAFE_CONVERT_BYTES_TO_STRING(data)."
    },
    {
      name        = "CategoryID"
      type        = "INTEGER"
      mode        = "NULLABLE"
    },
    {
      name        = "Level"
      type        = "INTEGER"
      mode        = "NULLABLE"
    },
    {
      name        = "ParentCategoryID"
      type        = "INTEGER"
      mode        = "NULLABLE"
    },
    {
      name        = "SubcategoryID"
      type        = "INTEGER"
      mode        = "NULLABLE"
    },
    {
      name        = "ad_count"
      type        = "INTEGER"
      mode        = "NULLABLE"
    },
  ])
}
