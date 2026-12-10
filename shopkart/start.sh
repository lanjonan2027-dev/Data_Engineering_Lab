#!/usr/bin/env bash
# STUDENTS: the one command to start the ShopKart lab platform. Safe to run every lab session.
#   cd ~/shopkart && ./start.sh
# First run: creates your settings, checks the machine, builds the image (a few minutes, needs internet).
# Later runs: start in seconds.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "Run ./start.sh as your normal user, without sudo."; exit 1
fi

echo "== 1/4 Settings"
[[ -f .env ]] || ./setup.sh
grep -q '^FX_HOST_PORT=' .env || echo "FX_HOST_PORT=8001" >> .env

echo; echo "== 2/4 Machine check"
if ! ./check_machine.sh; then
  echo; echo "Fix the FAIL lines above (or call your instructor), then run ./start.sh again."; exit 1
fi

echo; echo "== 3/4 Starting PostgreSQL, JupyterLab and the exchange-rate API"
if docker image inspect shopkart-jupyter:lab1 >/dev/null 2>&1; then
  docker compose up -d
else
  echo "First start: building the JupyterLab image (a few minutes). A 'pull access denied' message is expected."
  docker compose up -d --build
fi

echo; echo "== 4/4 Waiting for the services"
for i in $(seq 1 60); do
  pg=$(docker inspect -f '{{.State.Health.Status}}' shopkart-postgres 2>/dev/null || echo starting)
  jl=$(curl -s -o /dev/null -w '%{http_code}' http://localhost:"$(grep '^JUPYTER_HOST_PORT=' .env | cut -d= -f2)"/api 2>/dev/null || true)
  [[ "$pg" == healthy && "$jl" == 200 ]] && break
  sleep 2
done
docker compose ps

port=$(grep '^JUPYTER_HOST_PORT=' .env | cut -d= -f2)
token=$(grep '^JUPYTER_TOKEN=' .env | cut -d= -f2)
url="http://localhost:${port}/lab?token=${token}"
echo
echo "Ready. JupyterLab: ${url}"
if command -v xdg-open >/dev/null 2>&1 && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
  xdg-open "$url" >/dev/null 2>&1 || true
fi
echo "At the end of the session: docker compose stop"
