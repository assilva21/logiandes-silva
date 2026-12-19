import os, time
from common import connect_db, connect_rmq, publish_json
BATCH = int(os.getenv("OUTBOX_BATCH", "50"))
def main():
    user = os.getenv("RMQ_USER", "svc_pedidos")
    pwd = os.environ["RMQ_PASS_PEDIDOS"]
    db = conn = ch = None
    sent = 0
    while True:
        try:
            if db is None or db.closed:
                db = connect_db()
            if conn is None or conn.is_closed or ch is None or ch.is_closed:
                conn = connect_rmq(user, pwd)
                ch = conn.channel()
                ch.confirm_delivery()
                print("[OUTBOX] Conectado con confirms", flush=True)
            with db.cursor() as cur:
                q = "SELECT id,message_id,routing_key,payload FROM public.outbox WHERE enviado_en IS NULL ORDER BY id LIMIT %s FOR UPDATE SKIP LOCKED;"
                cur.execute(q, (BATCH,))
                rows = cur.fetchall()
            if not rows:
                db.rollback()
                time.sleep(0.1)
                continue
            ok_ids, err = [], None
            for oid, mid, rk, payload in rows:
                try:
                    publish_json(ch, "pedidos", rk, payload, str(mid))
                    ok_ids.append(oid)
                except Exception as e:
                    err = (oid, str(e)[:200])
                    break
            with db.cursor() as cur:
                if ok_ids:
                    u1 = "UPDATE public.outbox SET enviado_en=now(),intentos=intentos+1,ultimo_error=NULL WHERE id=ANY(%s);"
                    cur.execute(u1, (ok_ids,))
                if err:
                    u2 = "UPDATE public.outbox SET intentos=intentos+1,ultimo_error=%s WHERE id=%s;"
                    cur.execute(u2, (err[1], err[0]))
            db.commit()
            sent += len(ok_ids)
            if ok_ids and sent % 500 < len(ok_ids):
                print(f"[OUTBOX] Enviados={sent}", flush=True)
            if err:
                print(f"[OUTBOX] Fallo {err[0]}: {err[1]}", flush=True)
                try:
                    conn.close()
                except Exception:
                    pass
                conn = ch = None
                time.sleep(1)
        except Exception as e:
            print(f"[OUTBOX] Error: {e}", flush=True)
            try:
                if db and not db.closed:
                    db.rollback()
                    db.close()
            except Exception:
                pass
            try:
                if conn and conn.is_open:
                    conn.close()
            except Exception:
                pass
            db = conn = ch = None
            time.sleep(1)
if __name__ == "__main__":
    main()
