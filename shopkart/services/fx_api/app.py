"""ShopKart lab: offline copy of the Frankfurter exchange-rate API (v1 time-series endpoint only).

Serves real BRL->INR daily rates from brl_inr_snapshot.json (made once by the instructor with
fetch_snapshot.py), in the same JSON shape as https://api.frankfurter.dev/v1/<start>..<end>.

It also FAILS ON PURPOSE, the same way on every run, so retry logic can be tested:
  * months listed in FX_FAIL_503 answer 503 on the 1st and 2nd attempt, then 200
  * months listed in FX_FAIL_429 answer 429 with "Retry-After: 2" on the 1st attempt, then 200
A run starts when the first month (FX_RESET_MONTH, default 2016-09) is requested: that resets every
counter, so each run of the lab notebook sees the same failures. A client that retries a few times with
backoff always succeeds; a client that does not, loses those months.

Only the Python standard library is used.
"""
import json
import os
import sys
import threading
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

SNAPSHOT = os.environ.get("FX_SNAPSHOT", os.path.join(os.path.dirname(__file__), "brl_inr_snapshot.json"))
FAIL_503 = {m for m in os.environ.get("FX_FAIL_503", "2016-12,2017-06,2018-03").split(",") if m}
FAIL_429 = {m for m in os.environ.get("FX_FAIL_429", "2017-09,2018-08").split(",") if m}
RESET_MONTH = os.environ.get("FX_RESET_MONTH", "2016-09")
PORT = int(os.environ.get("FX_PORT", "8000"))

_lock = threading.Lock()
_attempts = {}  # request key -> number of attempts seen


def load_snapshot():
    try:
        with open(SNAPSHOT, encoding="utf-8") as f:
            snap = json.load(f)
        rates = {d: float(v) for d, v in snap["rates"].items()}
        return snap, rates, None
    except FileNotFoundError:
        return None, {}, f"snapshot file not found: {SNAPSHOT} (instructor: run services/fx_api/fetch_snapshot.py)"
    except (ValueError, KeyError) as e:
        return None, {}, f"snapshot file unreadable: {e}"


SNAP, RATES, SNAP_ERROR = load_snapshot()


class Handler(BaseHTTPRequestHandler):
    server_version = "ShopKartFX/1.0"

    def _send(self, status, body, headers=None):
        data = json.dumps(body).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):  # one line per request on stdout (docker logs shopkart-fx-api)
        sys.stdout.write("%s %s\n" % (self.log_date_time_string(), fmt % args))
        sys.stdout.flush()

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/health":
            if SNAP_ERROR:
                return self._send(503, {"status": "error", "message": SNAP_ERROR})
            days = sorted(RATES)
            return self._send(200, {"status": "ok", "base": "BRL", "symbol": "INR", "days": len(days),
                                    "first": days[0], "last": days[-1],
                                    "fail_503_months": sorted(FAIL_503), "fail_429_months": sorted(FAIL_429)})

        parts = url.path.strip("/").split("/")
        if len(parts) != 2 or parts[0] != "v1" or ".." not in parts[1]:
            return self._send(404, {"message": "not found; this lab API serves /v1/<start>..<end> only"})
        if SNAP_ERROR:
            return self._send(503, {"message": SNAP_ERROR})

        start_s, end_s = parts[1].split("..", 1)
        try:
            start, end = date.fromisoformat(start_s), date.fromisoformat(end_s)
        except ValueError:
            return self._send(422, {"message": "dates must be YYYY-MM-DD"})
        if end < start:
            return self._send(422, {"message": "end date is before start date"})
        qs = parse_qs(url.query)
        base = qs.get("base", ["EUR"])[0].upper()
        symbols = qs.get("symbols", [""])[0].upper()
        if base != "BRL" or symbols != "INR":
            return self._send(422, {"message": "this lab API serves base=BRL&symbols=INR only"})

        # Deliberate, repeatable failures keyed on the requested month.
        month = start_s[:7]
        with _lock:
            if month == RESET_MONTH and self.path not in _attempts:
                _attempts.clear()            # a new run begins: every month starts its failure pattern again
            n = _attempts.get(self.path, 0)
            _attempts[self.path] = n + 1
            if month == RESET_MONTH:
                _attempts.pop(self.path)     # the first month itself never fails, so it can always start a new run
        if month in FAIL_503 and n < 2:
            return self._send(503, {"message": "service temporarily unavailable, try again"})
        if month in FAIL_429 and n < 1:
            return self._send(429, {"message": "too many requests"}, {"Retry-After": "2"})

        days = [d for d in sorted(RATES) if start_s <= d <= end_s]
        if not days:
            return self._send(404, {"message": "no rates in this date range"})
        return self._send(200, {"amount": 1.0, "base": "BRL", "start_date": days[0], "end_date": days[-1],
                                "rates": {d: {"INR": RATES[d]} for d in days}})


if __name__ == "__main__":
    print(f"ShopKart FX API on port {PORT}; snapshot={'ERROR: ' + SNAP_ERROR if SNAP_ERROR else f'{len(RATES)} days'}",
          flush=True)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
