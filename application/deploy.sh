#!/usr/bin/env bash
set -euo pipefail

#to run this script do ./deploy_app_clean.sh <EC2_PUBLIC_IP> <PATH_TO_KEY.pem>
EC2_USER="ec2-user"
EC2_HOST="$1"
KEY_FILE="$2"
APP_DIR="/home/ec2-user/app"
SERVICE_NAME="ssrf-vuln"

ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no "$EC2_USER@$EC2_HOST" bash -s <<'EOF'
set -euo pipefail

APP_DIR="/home/ec2-user/app"
SERVICE_NAME="ssrf-vuln"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

echo "[remote] Installing Node.js & git..."
if command -v yum >/dev/null 2>&1; then
  sudo yum update -y
  curl -fsSL https://rpm.nodesource.com/setup_18.x | sudo bash -
  sudo yum install -y nodejs git
elif command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update -y
  curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
  sudo apt-get install -y nodejs git
else
  echo "[remote] Unknown distro, please install nodejs manually"
  exit 1
fi
cd "$APP_DIR"

echo "[remote] Installing npm dependencies..."
if [[ -f package-lock.json ]]; then
  npm ci
else
  npm install
fi

echo "[remote] Creating systemd service..."
sudo tee "$SERVICE_FILE" > /dev/null <<'SERVICE'
[Unit]
Description=SSRF Lab Vulnerable App
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/home/ec2-user/app
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=5
StandardOutput=file:/home/ec2-user/app.log
StandardError=file:/home/ec2-user/app.log

[Install]
WantedBy=multi-user.target
SERVICE

sudo systemctl daemon-reload
sudo systemctl enable "$SERVICE_NAME"
sudo systemctl restart "$SERVICE_NAME"

echo "[remote] App service started. Logs: /home/ec2-user/app.log"
EOF

echo "[*] Deployment complete. Test app at http://$EC2_HOST:3000"
