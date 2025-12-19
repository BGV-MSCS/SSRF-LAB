#!/usr/bin/env bash
set -euo pipefail

# to run this script we need to run it like
# ./deploy_proxy.sh <PROXY_PUBLIC_IP> /path/to/KEY.pem
if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <PROXY_PUBLIC_IP> /path/to/YOUR_KEY.pem"
  exit 1
fi

PROXY_IP="$1"
KEY_FILE="$2"
EC2_USER="ec2-user"
REMOTE_DIR="/home/ec2-user/proxy"
SERVICE_NAME="ssrf-proxy"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

# 1) copy files exclude node_modules if any
echo "[*] Copying proxy code to ${PROXY_IP}:${REMOTE_DIR}"
scp -i "$KEY_FILE" -o StrictHostKeyChecking=no -r proxy.js package.json "$EC2_USER@$PROXY_IP:/home/ec2-user/" 

# 2) remote install & setup systemd
ssh -i "$KEY_FILE" -o StrictHostKeyChecking=no "$EC2_USER@$PROXY_IP" bash -s <<'REMOTE'
set -euo pipefail

REMOTE_DIR="/home/ec2-user/proxy"
mkdir -p "$REMOTE_DIR"
# move files into proxy dir if they are directly in home
mv /home/ec2-user/proxy.js "$REMOTE_DIR/" 2>/dev/null || true
mv /home/ec2-user/package.json "$REMOTE_DIR/" 2>/dev/null || true

# install node / npm
if command -v yum >/dev/null 2>&1; then
  sudo yum update -y
  curl -fsSL https://rpm.nodesource.com/setup_18.x | sudo bash -
  sudo yum install -y nodejs git
elif command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update -y
  curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
  sudo apt-get install -y nodejs git
else
  echo "[remote] Please install nodejs & git manually"
  exit 1
fi

sudo chown -R ec2-user:ec2-user "$REMOTE_DIR"
cd "$REMOTE_DIR"

# install npm deps
npm install --production

# create systemd service
sudo tee /etc/systemd/system/ssrf-proxy.service > /dev/null <<'SERVICE'
[Unit]
Description=SSRF Lab Proxy
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/home/ec2-user/proxy
ExecStart=/usr/bin/node proxy.js
Restart=always
RestartSec=5
StandardOutput=append:/home/ec2-user/proxy.log
StandardError=append:/home/ec2-user/proxy.log

[Install]
WantedBy=multi-user.target
SERVICE

sudo systemctl daemon-reload
sudo systemctl enable ssrf-proxy
sudo systemctl restart ssrf-proxy

echo "[remote] Proxy service started. Logs: /home/ec2-user/proxy.log"
REMOTE

echo "[*] Done. You can check service with:"
echo "ssh -i $KEY_FILE ec2-user@$PROXY_IP 'sudo systemctl status ssrf-proxy -n 50'"
echo "ssh -i $KEY_FILE ec2-user@$PROXY_IP 'tail -n 200 /home/ec2-user/proxy.log'"
