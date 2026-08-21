#!/usr/bin/env bash
# Build the Vite frontend and publish it to an S3 static website bucket.
#   S3_BUCKET=my-bucket VITE_BACKEND_URL=http://<ec2-ip>/CSV bash deploy/deploy_frontend_s3.sh
# Optional: CLOUDFRONT_DISTRIBUTION_ID to invalidate the CDN cache after upload.
set -euo pipefail

: "${S3_BUCKET:?Set S3_BUCKET to the target bucket name}"
: "${VITE_BACKEND_URL:?Set VITE_BACKEND_URL to the backend API base URL, e.g. http://1.2.3.4/CSV}"

FRONTEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../frontendPart/CSV-Analyser" && pwd)"
cd "$FRONTEND_DIR"

npm ci
VITE_BACKEND_URL="$VITE_BACKEND_URL" npm run build

# Hashed assets can be cached forever, index.html must not be.
aws s3 sync dist "s3://$S3_BUCKET" --delete \
    --exclude index.html --cache-control "public,max-age=31536000,immutable"
aws s3 cp dist/index.html "s3://$S3_BUCKET/index.html" \
    --cache-control "no-cache,no-store,must-revalidate"

if [ -n "${CLOUDFRONT_DISTRIBUTION_ID:-}" ]; then
    aws cloudfront create-invalidation \
        --distribution-id "$CLOUDFRONT_DISTRIBUTION_ID" --paths "/*"
fi

echo "Uploaded to s3://$S3_BUCKET"
