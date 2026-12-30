#!/usr/bin/env bash
# Deploy muse2gate ke Railway.
# Pakai: bash deploy-railway.sh [nama-project]
set -euo pipefail

PROJECT="${1:-muse2gate}"
SERVICE="muse2gate"
DIR="muse2gate"
PORT_APP=8080

# Cek semua dependensi, pasang yang belum ada
pasang() {
  local s=""
  [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null && s="sudo"
  if command -v pkg >/dev/null && [ -n "${TERMUX_VERSION:-}" ]; then pkg install -y "$@"
  elif command -v apt-get >/dev/null; then $s apt-get update && $s apt-get install -y "$@"
  elif command -v dnf >/dev/null; then $s dnf install -y "$@"
  elif command -v apk >/dev/null; then $s apk add "$@"
  elif command -v pacman >/dev/null; then $s pacman -Sy --noconfirm "$@"
  elif command -v brew >/dev/null; then brew install "$@"
  else echo "Pasang manual dulu: $*"; return 1
  fi
}

kurang=()
for c in git openssl; do
  command -v "$c" >/dev/null || kurang+=("$c")
done
if ! command -v railway >/dev/null && ! command -v npm >/dev/null; then
  if [ -n "${TERMUX_VERSION:-}" ] || command -v brew >/dev/null; then kurang+=(nodejs); else kurang+=(nodejs npm); fi
fi
[ "${#kurang[@]}" -eq 0 ] || pasang "${kurang[@]}"

if ! command -v railway >/dev/null; then
  npm install -g @railway/cli || { echo "Gagal pasang Railway CLI. Coba: sudo npm install -g @railway/cli"; exit 1; }
fi

for c in git openssl railway; do
  command -v "$c" >/dev/null || { echo "'$c' masih belum ada. Pasang manual dulu."; exit 1; }
done

railway whoami >/dev/null 2>&1 || railway login --browserless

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
