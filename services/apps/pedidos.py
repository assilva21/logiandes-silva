import json, os, threading, time, uuid
from flask import Flask, jsonify, request
from psycopg2.pool import ThreadedConnectionPool
from common import make_event
POOL_MAX = int(os.getenv("DB_POOL_MAX", "20"))
app = Flask(__name__)
pool = None
pool_lock = threading.Lock()
sem = threading.BoundedSemaphore(POOL_MAX)
def get_pool():
    global pool
    with pool_lock:
        while pool is None:
            try:
                pool = ThreadedConnectionPool(
                    2, POOL_MAX,
                    host=os.environ["DB_HOST"],
                    port=int(os.getenv("DB_PORT", "5432")),
                    dbname=os.getenv("DB_NAME", "logiandes"),
                    user=os.environ["DB_USER"],
                    password=os.environ["DB_PASS"],
                    sslmode=os.getenv("DB_SSLMODE", "prefer"),
                    connect_timeout=5)
            except Exception as e:
                print(f"[DB] Esperando PG: {e}", flush=True)
                time.sleep(2)
    return pool
def acquire_conn():
    if not sem.acquire(timeout=10):
        raise TimeoutError("DB pool busy")
    try:
        return get_pool().getconn()
    except Exception:
        sem.release()
        raise
def release_conn(conn, close=False):
    try:
        get_pool().putconn(conn, close=close)
    finally:
        sem.release()
@app.get("/healthz")
def healthz():
    conn, broken = None, False
    try:
        conn = acquire_conn()
        with conn.cursor() as cur:
            cur.execute("SELECT 1;")
        return jsonify({"status": "ok"}), 200
    except Exception as e:
        broken = True
        return jsonify({"status": "error", "detail": str(e)}), 500
    finally:
        if conn is not None:
            release_conn(conn, close=broken)
@app.post("/pedidos")
def crear_pedido():
    b = request.get_json(force=True, silent=True) or {}
    cli = str(b.get("cliente", "cliente-demo"))
    monto = int(b.get("monto_centavos", 15000))
    sin_v = bool(b.get("simular_sin_vehiculo", False))
    fallos = b.get("simular_fallos") or {}
    p_uid, mid = str(uuid.uuid4()), str(uuid.uuid4())
    conn, broken = None, False
    try:
        conn = acquire_conn()
        with conn:
            with conn.cursor() as cur:
                q1 = "INSERT INTO public.pedidos (cliente,estado,pedido_uid,monto_centavos) VALUES (%s,'PENDIENTE',%s,%s) RETURNING id;"
                cur.execute(q1, (cli, p_uid, monto))
                pid = cur.fetchone()[0]
                d = {"cliente": cli, "monto_centavos": monto, "simular_sin_vehiculo": sin_v, "simular_fallos": fallos}
                ev = make_event("pedido.creado.v1", pid, p_uid, d, message_id=mid)
                q2 = "INSERT INTO public.outbox (message_id,pedido_id,tipo_evento,routing_key,version,payload) VALUES (%s,%s,'pedido.creado.v1','pedido.creado.v1','1.0',%s::jsonb);"
                cur.execute(q2, (mid, pid, json.dumps(ev)))
        return jsonify({"pedido_id": pid, "pedido_uid": p_uid, "message_id": mid, "estado": "PENDIENTE"}), 201
    except Exception as e:
        broken = True
        return jsonify({"error": str(e)}), 500
    finally:
        if conn is not None:
            release_conn(conn, close=broken)
if __name__ == "__main__":
    get_pool()
    app.run(host="0.0.0.0", port=8080, threaded=True)
