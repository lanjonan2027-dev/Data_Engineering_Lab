"""INSTRUCTOR, run once (needs internet): download real BRL->INR daily rates from Frankfurter
and save them as brl_inr_snapshot.json, which the offline lab API (app.py) serves to students.

    sudo docker exec shopkart-jupyter python services/fx_api/fetch_snapshot.py

Covers August 2016 to November 2018, one request per month (the dataset's orders run from
September 2016 to October 2018; the extra month on each side lets students forward-fill weekends).
"""
import json
import os
import sys
import time
from datetime import date, datetime, timedelta, timezone

import requests

API = "https://api.frankfurter.dev/v1"
FIRST, LAST = date(2016, 8, 1), date(2018, 11, 30)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "brl_inr_snapshot.json")


def months(first, last):
    d = first.replace(day=1)
    while d <= last:
        nxt = (d.replace(day=28) + timedelta(days=4)).replace(day=1)
        yield d, nxt - timedelta(days=1)
        d = nxt


def get(url, params, attempts=5):
    for i in range(1, attempts + 1):
        try:
            r = requests.get(url, params=params, timeout=20)
            if r.status_code == 200:
                return r.json()
            print(f"  attempt {i}: HTTP {r.status_code}")
        except requests.RequestException as e:
            print(f"  attempt {i}: {e.__class__.__name__}: {e}")
        time.sleep(2 ** i)
    sys.exit(f"FAILED after {attempts} attempts: {url}")


rates = {}
for start, end in months(FIRST, LAST):
    body = get(f"{API}/{start}..{end}", {"base": "BRL", "symbols": "INR"})
    month_rates = {d: v["INR"] for d, v in body.get("rates", {}).items() if start.isoformat() <= d <= end.isoformat()}
    if not 15 <= len(month_rates) <= 23:
        sys.exit(f"Unexpected number of days for {start:%Y-%m}: {len(month_rates)} (expected 15-23 business days)")
    rates.update(month_rates)
    print(f"{start:%Y-%m}: {len(month_rates)} days, BRL->INR {min(month_rates.values()):.4f}-{max(month_rates.values()):.4f}")
    time.sleep(0.3)

snapshot = {"source": API, "base": "BRL", "symbol": "INR",
            "fetched_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "first": min(rates), "last": max(rates), "days": len(rates), "rates": dict(sorted(rates.items()))}
tmp = OUT + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(snapshot, f, indent=1)
os.replace(tmp, OUT)
print(f"\nSaved {len(rates)} days ({snapshot['first']} to {snapshot['last']}) to {OUT}")
print("Restart the lab API to serve it: docker compose restart fx-api")
