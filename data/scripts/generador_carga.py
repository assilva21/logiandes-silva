import time
import csv
import os
import psycopg2

DSN = os.getenv("PG_DSN", "host=10.0.20.10 port=5432 dbname=logiandes user=appuser sslmode=require")
ACK_FILE = "data/evidencias/ultimo_ack.txt"
LOG_CSV = "data/evidencias/metricas_failover.csv"

def connect():
    return psycopg2.connect(DSN, connect_timeout=2)

def main():
    seq_id = 1
    conn = None
    with open(LOG_CSV, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["timestamp", "seq_id", "estado", "latencia_ms"])

        while True:
            t0 = time.perf_counter()
            ts = time.strftime("%H:%M:%S")
            try:
                if conn is None or conn.closed:
                    conn = connect()
                    conn.autocommit = True
                with conn.cursor() as cur:
                    cur.execute("INSERT INTO prueba_failover (id) VALUES (%s);", (seq_id,))
                lat_ms = round((time.perf_counter() - t0) * 1000, 2)
                with open(ACK_FILE, "w") as af:
                    af.write(str(seq_id))
                writer.writerow([ts, seq_id, "OK", lat_ms])
                f.flush()
                print(f"[{ts}] OK id={seq_id} lat={lat_ms}ms")
                seq_id += 1
            except Exception as e:
                lat_ms = round((time.perf_counter() - t0) * 1000, 2)
                writer.writerow([ts, seq_id, "ERROR", lat_ms])
                f.flush()
                print(f"[{ts}] ERROR: {e}")
                try:
                    if conn:
                        conn.close()
                except Exception:
                    pass
                conn = None
            time.sleep(0.05)

if __name__ == "__main__":
    main()