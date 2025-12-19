#!/usr/bin/env bash
# comm: ./testUser.sh <APP_PUBLIC_IP>
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <APP_PUBLIC_IP>"
  exit 1
fi

APP_IP="$1"

echo "=== Fetch allowed site (should succeed) ==="
curl -s "http://$APP_IP:3000/fetch?url=http://example.com" | jq .

echo
echo "=== Try metadata (should be detected/deceived) ==="
curl -s "http://$APP_IP:3000/fetch?url=http://169.254.169.254/latest/meta-data/iam/security-credentials/"

echo
echo "=== Status endpoint ==="
curl -s "http://$APP_IP:3000/_status" | jq .
