import json
import io
import os
import logging

from flask import Flask, request
from google.cloud import storage, pubsub_v1
import pandas as pd

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = Flask(__name__)

storage_client = storage.Client()
publisher = pubsub_v1.PublisherClient()

PROJECT_ID  = os.environ["PROJECT_ID"]
TOPIC_ID    = os.environ["TOPIC_ID"]
BUCKET_NAME = os.environ["BUCKET_NAME"]
TOPIC_PATH  = publisher.topic_path(PROJECT_ID, TOPIC_ID)

CHUNK_SIZE = 10_000  # rows processed at a time — keeps memory flat


def read_tsv_full(bucket, filename: str) -> pd.DataFrame:
    """Read a small reference TSV entirely into memory."""
    blob = bucket.blob(filename)
    content = blob.download_as_text(encoding="utf-8")
    return pd.read_csv(io.StringIO(content), sep="\t")


def read_tsv_chunks(bucket, filename: str, chunksize: int):
    """Stream a large TSV from GCS in chunks to keep memory low."""
    blob = bucket.blob(filename)
    content = blob.download_as_text(encoding="utf-8")
    return pd.read_csv(io.StringIO(content), sep="\t", chunksize=chunksize)


@app.route("/", methods=["POST"])
def handle_event():
    envelope = request.get_json(silent=True)
    if not envelope:
        return "bad request: no JSON body", 400

    object_name = envelope.get("name", "").strip()
    logger.info(f"Received event for file: {object_name}")

    if "adsinfo" not in object_name.lower():
        logger.info(f"Skipping non-adsinfo file: {object_name}")
        return "skipped", 200

    bucket = storage_client.bucket(BUCKET_NAME)

    # ── Resolve exact filename (GCS is case-sensitive) ─────────────────────
    # Find the actual object name in the bucket matching case-insensitively
    blobs = list(storage_client.list_blobs(BUCKET_NAME))
    blob_names = {b.name.lower(): b.name for b in blobs}
    object_name = blob_names.get(object_name.lower(), object_name)
    logger.info(f"Resolved filename: {object_name}")

    # ── SILVER: load small reference table fully ────────────────────────────
    logger.info("Reading category.tsv...")
    category_df = read_tsv_full(bucket, "category.tsv")
    category_df.columns = [c.strip() for c in category_df.columns]
    category_df = category_df.drop_duplicates().dropna()
    category_df["CategoryID"] = pd.to_numeric(category_df["CategoryID"], errors="coerce")
    logger.info(f"Category rows: {len(category_df)}")

    # ── GOLD: process adsinfo in chunks, accumulate counts ──────────────────
    logger.info(f"Processing {object_name} in chunks of {CHUNK_SIZE}...")
    combined_counts = {}

    for i, chunk in enumerate(read_tsv_chunks(bucket, object_name, CHUNK_SIZE)):
        chunk.columns = [c.strip() for c in chunk.columns]
        chunk = chunk.drop_duplicates().dropna(subset=["CategoryID"])
        chunk["CategoryID"] = pd.to_numeric(chunk["CategoryID"], errors="coerce")
        chunk = chunk.dropna(subset=["CategoryID"])

        merged = chunk.merge(category_df, on="CategoryID", how="inner")

        for _, row in merged.groupby(
            ["CategoryID", "Level", "ParentCategoryID", "SubcategoryID"]
        ).size().reset_index(name="count").iterrows():
            key = (
                int(row["CategoryID"]),
                int(row["Level"]),
                int(row["ParentCategoryID"]),
                int(row["SubcategoryID"]),
            )
            combined_counts[key] = combined_counts.get(key, 0) + int(row["count"])

        logger.info(f"Processed chunk {i+1}, running unique categories: {len(combined_counts)}")

    logger.info(f"Total unique category groups: {len(combined_counts)}")

    # ── PUBLISH: one message per gold row ───────────────────────────────────
    futures = []
    for (cat_id, level, parent_cat_id, sub_cat_id), count in combined_counts.items():
        record = {
            "CategoryID":       cat_id,
            "Level":            level,
            "ParentCategoryID": parent_cat_id,
            "SubcategoryID":    sub_cat_id,
            "ad_count":         count,
        }
        data = json.dumps(record).encode("utf-8")
        futures.append(publisher.publish(TOPIC_PATH, data))

    for f in futures:
        f.result()

    logger.info(f"Published {len(futures)} records successfully.")
    return f"published {len(futures)} records", 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", 8080)), debug=False)
