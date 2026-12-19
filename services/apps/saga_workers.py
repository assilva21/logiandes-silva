import json, os, time
from common import connect_db, connect_rmq, det_uuid, make_event, publish_json
ROLE = os.environ["ROLE"]
assert ROLE in ("credito", "vehiculos")
QUEUE = f"q.{ROLE}.comandos"
USER, PWD = os.getenv("RMQ_USER", "svc_saga"), os.environ["RMQ_PASS_SAGA"]
def pub_r(pub_ch, ev_type, pid, puid, data, sid, tag):
    out = make_event(ev_type, pid, puid, data, message_id=det_uuid(f"{sid}:{tag}"))
    publish_json(pub_ch, "saga.respuestas", "saga.respuesta", out)
def process(cur, pub_ch, ev):
    et, pid = ev["event_type"], int(ev["pedido_id"])
    puid = ev.get("correlation_id", str(pid))
    data = dict(ev.get("data") or {})
    sid = data["saga_id"]
    if ROLE == "credito":
        if et == "credito.reservar":
            q = "INSERT INTO saga.cupos_credito (pedido_id,monto_centavos,estado) VALUES (%s,%s,'RESERVADO') ON CONFLICT (pedido_id) DO NOTHING;"
            cur.execute(q, (pid, int(data.get("monto_centavos", 0))))
            pub_r(pub_ch, "CupoReservado", pid, puid, data, sid, "RESP_T2")
        elif et == "credito.liberar":
            cur.execute("UPDATE saga.cupos_credito SET estado='LIBERADO',actualizado_en=now() WHERE pedido_id=%s;", (pid,))
            pub_r(pub_ch, "CupoLiberado", pid, puid, data, sid, "RESP_C2")
    else:
        if et == "vehiculo.asignar":
            if data.get("simular_sin_vehiculo"):
                pub_r(pub_ch, "VehiculoNoDisponible", pid, puid, data, sid, "RESP_T3")
            else:
                vid = f"VEH-{(pid % 650) + 1:03d}"
                data["vehiculo_id"] = vid
                q = "INSERT INTO saga.vehiculos_asignados (pedido_id,vehiculo_id,estado) VALUES (%s,%s,'ASIGNADO') ON CONFLICT (pedido_id) DO NOTHING;"
                cur.execute(q, (pid, vid))
                pub_r(pub_ch, "VehiculoAsignado", pid, puid, data, sid, "RESP_T3")
        elif et == "vehiculo.liberar":
            cur.execute("UPDATE saga.vehiculos_asignados SET estado='LIBERADO',actualizado_en=now() WHERE pedido_id=%s;", (pid,))
            pub_r(pub_ch, "VehiculoLiberado", pid, puid, data, sid, "RESP_C3")
def main():
    db = None
    while True:
        conn = None
        try:
            conn = connect_rmq(USER, PWD)
            ch, pub_ch = conn.channel(), conn.channel()
            pub_ch.confirm_delivery()
            ch.basic_qos(prefetch_count=10)
            print(f"[W-{ROLE}] Escuchando {QUEUE}", flush=True)
            def on_msg(c, method, props, body):
                nonlocal db
                try:
                    ev = json.loads(body.decode())
                    mid = props.message_id or ev["message_id"]
                except Exception as e:
                    print(f"[W-{ROLE}] Invalido: {e}", flush=True)
                    c.basic_reject(method.delivery_tag, requeue=False)
                    return
                try:
                    if db is None or db.closed:
                        db = connect_db()
                    with db:
                        with db.cursor() as cur:
                            q = "INSERT INTO saga.mensajes_procesados (message_id,tipo_evento) VALUES (%s,%s) ON CONFLICT (message_id) DO NOTHING;"
                            cur.execute(q, (mid, ev["event_type"]))
                            if cur.rowcount == 1:
                                process(cur, pub_ch, ev)
                    c.basic_ack(method.delivery_tag)
                except Exception as e:
                    print(f"[W-{ROLE}] Error {mid}: {e}", flush=True)
                    try:
                        if db and not db.closed:
                            db.rollback()
                            db.close()
                    except Exception:
                        pass
                    db = None
                    c.basic_reject(method.delivery_tag, requeue=True)
                    time.sleep(0.5)
            ch.basic_consume(queue=QUEUE, on_message_callback=on_msg, auto_ack=False)
            ch.start_consuming()
        except Exception as e:
            print(f"[W-{ROLE}] Reconectando: {e}", flush=True)
            try:
                if conn and conn.is_open:
                    conn.close()
            except Exception:
                pass
            time.sleep(2)
if __name__ == "__main__":
    main()
