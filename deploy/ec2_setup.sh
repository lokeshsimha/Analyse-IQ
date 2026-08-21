#!/usr/bin/env bash
# Provision the Analyse-IQ Flask API on a fresh Ubuntu 22.04/24.04 EC2 instance.
# Run as the default `ubuntu` user:
#   curl -fsSL <raw-url>/deploy/ec2_setup.sh | bash
# or after cloning: bash deploy/ec2_setup.sh
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/lokeshsimha/Analyse-IQ.git}"
APP_DIR="${APP_DIR:-/home/ubuntu/Analyse-IQ}"
BACKEND_DIR="$APP_DIR/Backend_Part"

sudo apt-get update
sudo apt-get install -y python3-venv python3-pip nginx git

if [ ! -d "$APP_DIR/.git" ]; then
    git clone "$REPO_URL" "$APP_DIR"
else
    git -C "$APP_DIR" pull --ff-only
fi

python3 -m venv "$BACKEND_DIR/venv"
"$BACKEND_DIR/venv/bin/pip" install --upgrade pip
"$BACKEND_DIR/venv/bin/pip" install -r "$BACKEND_DIR/requirements.txt"

if [ ! -f "$BACKEND_DIR/.env" ]; then
    cp "$BACKEND_DIR/.env.example" "$BACKEND_DIR/.env"
    echo "Created $BACKEND_DIR/.env from the example - fill in the real values, then re-run this script."
fi

sudo cp "$APP_DIR/deploy/analyse-iq.service" /etc/systemd/system/analyse-iq.service
sudo systemctl daemon-reload
sudo systemctl enable --now analyse-iq
sudo systemctl restart analyse-iq

sudo cp "$APP_DIR/deploy/nginx-analyse-iq.conf" /etc/nginx/sites-available/analyse-iq
sudo ln -sf /etc/nginx/sites-available/analyse-iq /etc/nginx/sites-enabled/analyse-iq
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl restart nginx

echo "Done. API health check:"
curl -fsS http://127.0.0.1/CSV || echo "API not responding yet - check: sudo journalctl -u analyse-iq -n 50"
