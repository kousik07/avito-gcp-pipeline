# ── Source bucket: where TSV files are manually uploaded ───────────────────
resource "google_storage_bucket" "source" {
  name          = var.source_bucket_name
  location      = var.region
  force_destroy = true

  uniform_bucket_level_access = true

  lifecycle_rule {
    action { type = "Delete" }
    condition { age = 30 }   # auto-delete files after 30 days
  }

  depends_on = [google_project_service.apis]
}
