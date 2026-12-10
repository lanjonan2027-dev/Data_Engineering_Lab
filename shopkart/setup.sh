#!/usr/bin/env bash
# One-time setup for the ShopKart lab stack. Safe to run again: it never overwrites .env.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "$(id -u)" -eq 0 ]]; then
  echo "ERROR: run ./setup.sh as your normal user, not with sudo or as root."
  echo "       Files created in JupyterLab must belong to you, not to root."
  exit 1
fi

mkdir -p data/olist data/sources data/raw data/state data/bronze data/silver data/gold notebooks sql dags logs

if [[ -f .env ]]; then
  echo ".env already exists; leaving it unchanged."
else
  rand() { python3 -c 'import secrets; print(secrets.token_urlsafe(24))'; }
  sed -e "s/^HOST_UID=.*/HOST_UID=$(id -u)/" \
      -e "s/^HOST_GID=.*/HOST_GID=$(id -g)/" \
      -e "s/^PG_PASSWORD=.*/PG_PASSWORD=$(rand)/" \
      -e "s/^JUPYTER_TOKEN=.*/JUPYTER_TOKEN=$(rand)/" \
      .env.example > .env
  chmod 600 .env
  echo "Created .env with your UID/GID and random passwords."
fi

shopt -s nullglob
csvs=(data/olist/*.csv)
n_csv=${#csvs[@]}
if [[ "$n_csv" -ne 9 ]]; then
  echo "WARNING: expected 9 CSV files in data/olist, found $n_csv."
  echo "         Unzip the Kaggle archive first: unzip archive.zip -d data/olist"
else
  echo "Found all 9 Olist CSV files in data/olist."
fi

echo
echo "Settings ready."
