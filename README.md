# Avito GCP Event-Driven Pipeline

A fully serverless, event-driven data pipeline on Google Cloud Platform that automatically transforms and loads Avito ad data into BigQuery whenever a new TSV file is uploaded.

## Architecture

```
adsinfo.tsv upload
      │
      ▼
GCS Bucket (avito-source-tsv)
      │  object.finalized event
      ▼
Eventarc Trigger
      │  HTTP POST
      ▼
Cloud Run Service  ◄── Docker image (Artifact Registry)
      │  reads category.tsv + adsinfo.tsv
      │  Bronze → Silver → Gold transformation
      │  publishes JSON messages
      ▼
Pub/Sub Topic (avito-gold-events)
      │  BigQuery sink subscription
      ▼
BigQuery Table (category_ads_count)
      │
      ▼
BigQuery View (category_ads_view)  ← query this for clean results
```

## Pipeline Steps

| Step | Resource | What happens |
|------|----------|--------------|
| 1 | GCS Bucket | TSV files uploaded manually |
| 2 | Eventarc | Detects upload, fires HTTP POST to Cloud Run |
| 3 | Cloud Run | Reads files, transforms data (Bronze→Silver→Gold) |
| 4 | Pub/Sub | Receives one JSON message per aggregated record |
| 5 | BigQuery | Sink subscription writes rows automatically |

## Data Transformation

The pipeline replicates a medallion architecture:

- **Bronze** — raw TSV files read from GCS
- **Silver** — deduplicated, null-dropped data
- **Gold** — `adsinfo` joined with `category` on `CategoryID`, grouped and counted per category

Output schema:

| Column | Type | Description |
|--------|------|-------------|
| CategoryID | INTEGER | Category identifier |
| Level | INTEGER | Category depth level |
| ParentCategoryID | INTEGER | Parent category |
| SubcategoryID | INTEGER | Subcategory |
| ad_count | INTEGER | Number of ads in this category |

## Project Structure

```
avito-pipeline/
├── app/
│   ├── main.py              # Flask app — transformation logic
│   ├── requirements.txt     # Python dependencies
│   └── Dockerfile           # Container definition
└── terraform/
    ├── main.tf              # Provider + API enablement
    ├── variables.tf         # Input variable declarations
    ├── terraform.tfvars.example  # Template — copy to terraform.tfvars
    ├── gcs.tf               # Source GCS bucket
    ├── pubsub.tf            # Pub/Sub topic + BigQuery sink subscription
    ├── bigquery.tf          # Dataset + raw table + parsed view
    ├── cloud_run.tf         # Cloud Run service + Artifact Registry
    ├── eventarc.tf          # GCS event trigger
    ├── iam.tf               # All service accounts and permissions
    └── outputs.tf           # Useful resource URLs and names
```

## Prerequisites

- GCP account with billing enabled
- Tools installed: `gcloud`, `terraform >= 1.5`, `docker`, `python 3.11`

## Setup & Deployment

### 1. Authenticate with GCP

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID
gcloud auth configure-docker us-central1-docker.pkg.dev
```

### 2. Configure Terraform variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your project ID and bucket name
```

### 3. Initialize and apply Terraform

```bash
terraform init
terraform apply
```

This creates all GCP resources: GCS bucket, Pub/Sub topic, BigQuery dataset/table, Artifact Registry, Cloud Run service, Eventarc trigger, and all IAM permissions.

### 4. Build and push the Docker image

```bash
cd ../app
docker build -t us-central1-docker.pkg.dev/YOUR_PROJECT/avito-repo/avito-transformer:latest .
docker push us-central1-docker.pkg.dev/YOUR_PROJECT/avito-repo/avito-transformer:latest
```

### 5. Deploy updated Cloud Run image

```bash
gcloud run deploy avito-transformer \
  --image us-central1-docker.pkg.dev/YOUR_PROJECT/avito-repo/avito-transformer:latest \
  --region us-central1 \
  --project YOUR_PROJECT
```

### 6. Run the pipeline

Upload `category.tsv` first, then `adsinfo.tsv` to trigger processing:

```bash
gsutil cp category.tsv gs://YOUR_BUCKET/category.tsv
gsutil cp adsinfo.tsv  gs://YOUR_BUCKET/adsinfo.tsv
```

### 7. Query results

```sql
SELECT * FROM `YOUR_PROJECT.avito_pipeline.category_ads_view`
ORDER BY ad_count DESC
LIMIT 20;
```

## Monitoring

Check Cloud Run logs:
```bash
gcloud logging read \
  "resource.type=cloud_run_revision AND resource.labels.service_name=avito-transformer" \
  --project=YOUR_PROJECT --limit=50 --freshness=10m
```

Check row count in BigQuery:
```bash
bq query --use_legacy_sql=false \
  "SELECT COUNT(*) FROM YOUR_PROJECT.avito_pipeline.category_ads_count"
```

## Teardown

To delete all GCP resources:
```bash
cd terraform
terraform destroy
```

## GCP Resources Created

| Resource | Name | Purpose |
|----------|------|---------|
| GCS Bucket | avito-source-tsv | Receives uploaded TSV files |
| Cloud Run | avito-transformer | Runs transformation logic |
| Artifact Registry | avito-repo | Stores Docker image |
| Pub/Sub Topic | avito-gold-events | Receives transformed records |
| Pub/Sub Subscription | avito-gold-events-bq-sink | Writes to BigQuery |
| BigQuery Dataset | avito_pipeline | Contains table and view |
| BigQuery Table | category_ads_count | Raw Pub/Sub message storage |
| BigQuery View | category_ads_view | Human-readable query layer |
| Eventarc Trigger | avito-gcs-trigger | Watches for GCS uploads |

## Tech Stack

- **Infrastructure**: Terraform
- **Compute**: Google Cloud Run (serverless)
- **Storage**: Google Cloud Storage
- **Messaging**: Google Pub/Sub
- **Data Warehouse**: Google BigQuery
- **Eventing**: Google Eventarc
- **Language**: Python 3.11
- **Libraries**: Flask, pandas, google-cloud-storage, google-cloud-pubsub
