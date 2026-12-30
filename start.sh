#!/usr/bin/env bash
# Deploy muse2gate ke Railway.
# Pakai: bash deploy-railway.sh [nama-project]
set -euo pipefail

PROJECT="${1:-muse2gate}"
SERVICE="muse2gate"
DIR="muse2gate"
PORT_APP=8080

for c in git openssl; do
  command -v "$c" >/dev/null || { echo "Butuh '$c', pasang dulu."; exit 1; }
done

[ -d "$DIR/.git" ] || git clone --depth 1 https://github.com/h4rcakedv/muse2gate.git "$DIR"
cd "$DIR"

# Railway menolak instruksi VOLUME di Dockerfile
sed -i.bak '/^[[:space:]]*VOLUME/d' Dockerfile && rm -f Dockerfile.bak

ADMIN_TOKEN="$(openssl rand -hex 32)"
API_KEY="sk-$(openssl rand -hex 24)"

railway init --name "$PROJECT"
railway add --service "$SERVICE"
railway service "$SERVICE"

railway variables --service "$SERVICE" --skip-deploys \
  --set "ADMIN_TOKEN=$ADMIN_TOKEN" \
  --set "API_KEYS=$API_KEY" \
  --set "MUSE2GATE_LANGUAGE=id" \
  --set "MUSE_CONNECT_HOST=0.0.0.0" \
  --set "MUSE_CONNECT_PORT=$PORT_APP" \
  --set "PORT=$PORT_APP" \
  --set "MUSE_CONNECT_DATA_DIR=/data" \
  --set "RAILWAY_RUN_UID=0"

# Simpan token dulu, supaya tidak hilang kalau langkah berikutnya gagal
umask 077
printf 'ADMIN_TOKEN=%s\nAPI_KEY=%s\n' "$ADMIN_TOKEN" "$API_KEY" > ../railway-secrets.txt

# Volume agar login dan database tidak hilang saat redeploy
railway volume add --mount-path /data

railway up --service "$SERVICE" --detach
railway domain --service "$SERVICE" --port "$PORT_APP"

echo
echo "Selesai. Buka https://<domain-di-atas>/cookie"
echo "Token admin dan API key ada di railway-secrets.txt"
echo "Cek log: railway logs --service $SERVICE"
