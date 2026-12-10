#!/usr/bin/env bash
# Checks that this machine can run the ShopKart lab stack. Run it as the student user (no sudo).
# Every line prints OK, WARN or FAIL; fix every FAIL before the lab starts.
cd "$(dirname "$0")"
fails=0
ok()   { echo "OK    $*"; }
warn() { echo "WARN  $*"; }
fail() { echo "FAIL  $*"; fails=$((fails + 1)); }

if docker info >/dev/null 2>&1; then ok "Docker runs without sudo"
else fail "Docker needs sudo or is not running. Ask the lab admin to add this user to the 'docker' group."; fi

if docker compose version >/dev/null 2>&1; then ok "Docker Compose v2 ($(docker compose version --short))"
else fail "Docker Compose v2 missing ('docker compose' must work; old 'docker-compose' v1 is not enough)"; fi

if command -v git >/dev/null 2>&1; then ok "Git $(git --version | awk '{print $3}')"
else fail "Git missing (Lab 1 task 5). Ask the lab admin: sudo apt install git"; fi

mem_gb=$(awk '/MemTotal/ {printf "%.1f", $2/1048576}' /proc/meminfo)
if awk "BEGIN {exit !($mem_gb >= 15)}"; then ok "RAM ${mem_gb} GB"
else warn "RAM ${mem_gb} GB; the course is sized for 16 GB"; fi

free_gb=$(df -Pk . | awk 'NR==2 {printf "%.0f", $4/1048576}')
if [[ "$free_gb" -ge 15 ]]; then ok "Free disk ${free_gb} GB in $(pwd)"
else fail "Free disk ${free_gb} GB; need at least 15 GB (images, database, lake files)"; fi

for port in 5433 8888 8001; do
  if ss -ltn 2>/dev/null | grep -q ":${port}\b"; then
    if docker ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | grep -q "shopkart.*:${port}->"; then ok "Port ${port} in use by the ShopKart stack"
    else fail "Port ${port} is used by another program; change it in .env"; fi
  else ok "Port ${port} free"; fi
done

online=no
if curl -sf -m 8 -o /dev/null https://pypi.org/simple/pip/ && curl -s -m 8 -o /dev/null https://registry-1.docker.io/v2/; then
  online=yes
fi
if docker image inspect shopkart-jupyter:lab1 >/dev/null 2>&1; then ok "Image shopkart-jupyter:lab1 present"
elif [[ $online == yes ]]; then warn "Image shopkart-jupyter:lab1 not built yet: the first 'docker compose up -d --build' builds it (internet OK, a few minutes)"
else fail "Image shopkart-jupyter:lab1 missing and no internet to build it. Load it: gunzip -c <lab-share>/shopkart_images_lab1.tar.gz | docker load"; fi
if docker image inspect postgres:16 >/dev/null 2>&1; then ok "Image postgres:16 present"
elif [[ $online == yes ]]; then warn "Image postgres:16 not downloaded yet: the first 'docker compose up -d' downloads it"
else fail "Image postgres:16 missing and no internet. Load it from shopkart_images_lab1.tar.gz"; fi

shopt -s nullglob
csvs=(data/olist/*.csv)
if [[ ${#csvs[@]} -eq 9 ]]; then ok "All 9 Olist CSV files in data/olist"
else fail "Found ${#csvs[@]} CSV files in data/olist, expected 9 (unzip archive.zip -d data/olist)"; fi

if [[ -f .env ]]; then ok ".env exists"; else fail ".env missing; run ./setup.sh"; fi

echo
if [[ $fails -eq 0 ]]; then echo "Machine ready. Start the stack with: docker compose up -d"
else echo "$fails problem(s) to fix first."; exit 1; fi
