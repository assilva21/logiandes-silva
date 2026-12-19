import json, os, time
import psycopg2
from common import connect_db, connect_rmq, get_attempts, send_retry
DOMAIN = os.environ["DOMAIN"]
assert DOMAIN in ("rastreo", "facturacion", "notificaciones")
QUEUE = os.environ["QUEUE_NAME"]
USER, PWD = os.environ["RMQ_USER"], os.environ["RMQ_PASS"]
PREFETCH = int(os.getenv("PREFETCH", "10"))
def apply_effect(cur, ev):
    pid, data = int(ev["pedido_id"]), ev.get("data") or {}
    if DOMAIN == "rastreo":
        q = "INSERT INTO rastreo.envios (pedido_id,guia,estado) VALUES (%s,%s,'GUIA_GENERADA') ON CONFLICT (pedido_id) DO NOTHING;"
        cur.execute(q, (pid, f"LA-{pid:07d}"))
    elif DOMAIN == "facturacion":
        q = "INSERT INTO facturacion.facturas (pedido_id,monto_centavos,estado) VALUES (%s,%s,'EMITIDA') ON CONFLICT (pedido_id) DO NOTHING;"
        cur.execute(q, (pid, int(data.get("monto_centavos", 0))))
    else:
        et = ev["event_type"]
        q = "INSERT INTO notificaciones.envios_notificacion (pedido_id,tipo_evento,canal,mensaje) VALUES (%s,%s,'EMAIL',%s) ON CONFLICT (pedido_id,tipo_evento,canal) DO NOTHING;"
        cur.execute(q, (pid, et, f"Evento {et} para pedido {pid}"))
def main():
    db = None
    while True:
        conn = None
        try:
            conn = connect_rmq(USER, PWD)
            ch, pub_ch = conn.channel(), conn.channel()
            pub_ch.confirm_delivery()
            ch.basic_qos(prefetch_count=PREFETCH)
            print(f"[{DOMAIN}] Escuchando {QUEUE}", flush=True)
            def on_msg(c, method, props, body):
                nonlocal db
                att = get_attempts(props)
                try:
                    ev = json.loads(body.decode())
                    mid = props.message_id or ev["message_id"]
                    int(ev["pedido_id"])
                except Exception as e:
                    print(f"[{DOMAIN}] Invalido -> DLQ: {e}", flush=True)
                    c.basic_reject(method.delivery_tag, requeue=False)
                    return
                sim = ((ev.get("data") or {}).get("simular_fallos") or {}).get(DOMAIN)
                if sim == "permanente":
                    print(f"[{DOMAIN}] Permanente {mid} -> DLQ", flush=True)
                    c.basic_reject(method.delivery_tag, requeue=False)
                    return
                if sim == "agotar" or (sim == "transitorio" and att < 2):
                    if att + 1 <= 3:
                        print(f"[{DOMAIN}] Reintento {att+1}/3 {mid}", flush=True)
                        send_retry(pub_ch, DOMAIN, body, props, att + 1)
                        c.basic_ack(method.delivery_tag)
                    else:
                        print(f"[{DOMAIN}] Agotado {mid} -> DLQ", flush=True)
                        c.basic_reject(method.delivery_tag, requeue=False)
                    return
                try:
                    if db is None or db.closed:
                        db = connect_db()
                    with db:
                        with db.cursor() as cur:
                            q = f"INSERT INTO {DOMAIN}.mensajes_procesados (message_id,tipo_evento) VALUES (%s,%s) ON CONFLICT (message_id) DO NOTHING;"
                            cur.execute(q, (mid, ev["event_type"]))
                            if cur.rowcount == 1:
                                apply_effect(cur, ev)
                            else:
                                print(f"[{DOMAIN}] DUP {mid}", flush=True)
                    c.basic_ack(method.delivery_tag)
                except psycopg2.Error as e:
                    print(f"[{DOMAIN}] Error DB: {e}", flush=True)
                    try:
                        if db and not db.closed:
                            db.rollback()
                            db.close()
                    except Exception:
                        pass
                    db = None
                    if att < 3:
                        send_retry(pub_ch, DOMAIN, body, props, att + 1)
                        c.basic_ack(method.delivery_tag)
                    else:
                        c.basic_reject(method.delivery_tag, requeue=False)
            ch.basic_consume(queue=QUEUE, on_message_callback=on_msg, auto_ack=False)
            ch.start_consuming()
        except Exception as e:
            print(f"[{DOMAIN}] Reconectando: {e}", flush=True)
            try:
                if conn and conn.is_open:
                    conn.close()
            except Exception:
                pass
            time.sleep(2)
if __name__ == "__main__":
    main()
