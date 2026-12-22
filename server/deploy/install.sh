#!/usr/bin/env bash
set -euo pipefail

APP_DIR=${APP_DIR:-/opt/nihongo}
REPO_DIR=$(cd "$(dirname "$0")/../.." && pwd)

sudo apt-get update
sudo apt-get install -y python3 python3-venv python3-pip nginx rsync

sudo mkdir -p "$APP_DIR/server/data"
sudo rsync -a --delete \
  --exclude '.venv' \
  --exclude '.env' \
  --exclude 'data' \
  --exclude '__pycache__' \
  --exclude '.pytest_cache' \
  "$REPO_DIR/server/" "$APP_DIR/server/"
cd "$APP_DIR/server"
sudo python3 -m venv .venv
sudo .venv/bin/pip install -r requirements.txt

if [ ! -f .env ]; then
  sudo cp .env.example .env
  echo "Edit $APP_DIR/server/.env and set APP_TOKEN and DASHSCOPE_API_KEY"
fi
sudo chown -R www-data:www-data "$APP_DIR"

sudo cp "$REPO_DIR/server/deploy/nihongo.service" /etc/systemd/system/nihongo.service
sudo cp "$REPO_DIR/server/deploy/nginx.conf" /etc/nginx/sites-available/nihongo
sudo ln -sfn /etc/nginx/sites-available/nihongo /etc/nginx/sites-enabled/nihongo
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl daemon-reload
sudo systemctl enable --now nihongo
sudo nginx -t
sudo systemctl reload nginx

echo "Health check: curl -s http://127.0.0.1/v1/health"
