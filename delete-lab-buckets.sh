#!/usr/bin/env bash

set -euo pipefail
export AWS_PAGER=""

if [[ "$#" -eq 0 ]]; then
  echo "Usage: $0 BUCKET_NAME [BUCKET_NAME ...]" >&2
  exit 2
fi

BUCKETS=("$@")

echo "The following buckets and all of their contents will be permanently deleted:"
printf '  - %s\n' "${BUCKETS[@]}"

read -r -p "Type DELETE to continue: " CONFIRM

if [[ "$CONFIRM" != "DELETE" ]]; then
  echo "Cancelled."
  exit 1
fi

for BUCKET in "${BUCKETS[@]}"; do
  echo
  echo "=================================================="
  echo "Processing: $BUCKET"
  echo "=================================================="

  REGION=$(aws s3api get-bucket-location \
    --bucket "$BUCKET" \
    --query LocationConstraint \
    --output text)

  if [[ "$REGION" == "None" || "$REGION" == "null" ]]; then
    REGION="us-east-1"
  fi

  echo "Region: $REGION"

  # Remove current/unversioned objects. In versioned buckets this
  # may create delete markers, which the loop below also removes.
  aws s3 rm "s3://${BUCKET}" \
    --recursive \
    --region "$REGION"

  # Permanently remove all historical versions and delete markers,
  # up to 1,000 per iteration.
  while true; do
    LIST_FILE=$(mktemp)
    DELETE_FILE=$(mktemp)

    aws s3api list-object-versions \
      --bucket "$BUCKET" \
      --region "$REGION" \
      --max-keys 1000 \
      --output json \
      > "$LIST_FILE"

    COUNT=$(python3 - "$LIST_FILE" "$DELETE_FILE" <<'PY'
import json
import sys

list_file, delete_file = sys.argv[1], sys.argv[2]

with open(list_file, "r", encoding="utf-8") as source:
    data = json.load(source)

objects = []

for item in data.get("Versions", []):
    objects.append({
        "Key": item["Key"],
        "VersionId": item["VersionId"]
    })

for item in data.get("DeleteMarkers", []):
    objects.append({
        "Key": item["Key"],
        "VersionId": item["VersionId"]
    })

with open(delete_file, "w", encoding="utf-8") as destination:
    json.dump({
        "Objects": objects,
        "Quiet": True
    }, destination)

print(len(objects))
PY
)

    if [[ "$COUNT" -eq 0 ]]; then
      rm -f "$LIST_FILE" "$DELETE_FILE"
      break
    fi

    echo "Deleting $COUNT versions/delete markers..."

    aws s3api delete-objects \
      --bucket "$BUCKET" \
      --region "$REGION" \
      --delete "file://${DELETE_FILE}" \
      --output json

    rm -f "$LIST_FILE" "$DELETE_FILE"
  done

  aws s3api delete-bucket \
    --bucket "$BUCKET" \
    --region "$REGION"

  echo "Deleted bucket: $BUCKET"
done

echo
echo "All specified buckets were deleted."
