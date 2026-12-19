import argparse, csv, json, random, time, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
URL = "http://127.0.0.1:8080/pedidos"
def send(seq, sin_v):
    body = {"cliente": f"carga-{seq}", "monto_centavos": 10000 + (seq % 50) * 100}
    if sin_v:
        body["simular_sin_vehiculo"] = True
    req = urllib.request.Request(URL, data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json"}, method="POST")
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            r.read()
            return r.status, round((time.perf_counter() - t0) * 1000, 2)
    except urllib.error.HTTPError as e:
        e.read()
        return e.code, round((time.perf_counter() - t0) * 1000, 2)
    except Exception:
        return 0, round((time.perf_counter() - t0) * 1000, 2)
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rate", type=int, default=50)
    ap.add_argument("--duration", type=int, default=300)
    ap.add_argument("--fail-pct", type=float, default=5.0)
    ap.add_argument("--workers", type=int, default=15)
    ap.add_argument("--out", default="messaging/evidencias/carga_e5.csv")
    a = ap.parse_args()
    total = a.rate * a.duration
    ok = err = comp = 0
    t_start = time.monotonic()
    futs = []
    with ThreadPoolExecutor(max_workers=a.workers) as ex, open(a.out, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["ts_utc", "seq", "status", "lat_ms", "sin_vehiculo"])
        for i in range(1, total + 1):
            wait = (t_start + (i - 1) / a.rate) - time.monotonic()
            if wait > 0:
                time.sleep(wait)
            sv = random.random() * 100.0 < a.fail_pct
            comp += 1 if sv else 0
            futs.append((i, sv, ex.submit(send, i, sv)))
            if i % (a.rate * 10) == 0 or i == total:
                print(f"[CARGA] enviados={i}/{total} t={time.monotonic()-t_start:.1f}s", flush=True)
        for i, sv, fut in futs:
            st, ms = fut.result()
            ok += 1 if st == 201 else 0
            err += 0 if st == 201 else 1
            w.writerow([datetime.now(timezone.utc).isoformat(), i, st, ms, int(sv)])
    el = time.monotonic() - t_start
    print(f"FIN ok={ok} err={err} saga_cancel={comp} dur={el:.1f}s rate={ok/el:.1f}/s csv={a.out}")
if __name__ == "__main__":
    main()
