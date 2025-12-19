#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <EC2_PUBLIC_IP> /path/to/YOUR_KEY.pem"
  exit 1
fi

EC2_USER="ec2-user"
EC2_HOST="$1"
KEY_FILE="$2"
REMOTE_APP_DIR="/home/ec2-user/app"
SERVICE_NAME="ssrf-defended"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

echo "[*] Copying defended server files to ${EC2_HOST}:${REMOTE_APP_DIR}"
scp -i "$KEY_FILE" -o StrictHostKeyChecking=no server_defended.js package.json "$EC2_USER@$EC2_HOST:/home/ec2-user/" 

ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no "$EC2_USER@$EC2_HOST" bash -s <<'REMOTE'
set -euo pipefail
REMOTE_APP_DIR="/home/ec2-user/app"
SERVICE_NAME="ssrf-defended"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

mkdir -p "$REMOTE_APP_DIR"
# Move files into app dir if scp put them in home
mv /home/ec2-user/server_defended.js "$REMOTE_APP_DIR/" 2>/dev/null || true
mv /home/ec2-user/package.json "$REMOTE_APP_DIR/" 2>/dev/null || true

# Install node if missing
if command -v yum >/dev/null 2>&1; then
  sudo yum update -y
  curl -fsSL https://rpm.nodesource.com/setup_18.x | sudo bash -
  sudo yum install -y nodejs git
elif command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update -y
  curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
  sudo apt-get install -y nodejs git
fi

sudo chown -R ec2-user:ec2-user "$REMOTE_APP_DIR"
cd "$REMOTE_APP_DIR"

# Install dependencies
if [[ -f package-lock.json ]]; then
  npm ci || npm install
else
  npm install || true
fi

# Create systemd service
sudo tee "$SERVICE_FILE" > /dev/null <<'SERVICE'
[Unit]
Description=SSRF Lab Defended App
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/home/ec2-user/app
ExecStart=/usr/bin/node server_defended.js
Restart=always
RestartSec=5
StandardOutput=file:/home/ec2-user/defended_app.log
StandardError=file:/home/ec2-user/defended_app.log

[Install]
WantedBy=multi-user.target
SERVICE

sudo systemctl daemon-reload
sudo systemctl enable "$SERVICE_NAME"
sudo systemctl restart "$SERVICE_NAME"

echo "[remote] ssrf-defended service started. Logs: /home/ec2-user/defended_app.log"
REMOTE

echo "[*] Done. Defended app should be reachable at http://$EC2_HOST:3000"
