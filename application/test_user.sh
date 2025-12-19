#!/usr/bin/env bash
# Usage: ./test_user.sh <APP_PUBLIC_IP>
set -euo pipefail
APP_IP="$1"
if [[ -z "$APP_IP" ]]; then echo "Usage: $0 <app_public_ip>"; exit 1; fi

echo "[*] Logging in to get JWT..."
LOGIN=$(curl -s -X POST "http://$APP_IP:3000/login" -H "Content-Type: application/json" -d '{"username":"student"}')
echo "Login response: $LOGIN"
TOKEN=$(echo "$LOGIN" | jq -r '.token')
echo "[*] Token: $TOKEN"

echo "[*] Fetch example.com via SSRF (app server will fetch)"
curl -s -H "Authorization: Bearer $TOKEN" "http://$APP_IP:3000/fetch?url=http://example.com" | jq .
