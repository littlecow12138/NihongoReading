#!/usr/bin/env bash
set -euo pipefail

APP_DIR=${APP_DIR:-/opt/nihongo}
REPO_DIR=$(cd "$(dirname "$0")/../.." && pwd)
NGINX_SITE=${NGINX_SITE:-/etc/nginx/sites-available/tripplan-api}

sudo apt-get update
sudo apt-get install -y python3 python3-venv python3-pip rsync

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
sudo systemctl daemon-reload
sudo systemctl enable --now nihongo

if [ -f "$NGINX_SITE" ] && ! grep -q 'location \^~ /v1/' "$NGINX_SITE"; then
  echo "Add server/deploy/nginx-v1.location.conf to each sunjingshuang.tech server block in $NGINX_SITE"
  echo "Then run: sudo nginx -t && sudo systemctl reload nginx"
fi

echo "Health check: curl -s https://sunjingshuang.tech/v1/health"
