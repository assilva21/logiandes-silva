import json, os, time
from common import connect_db, connect_rmq, det_uuid, make_event, publish_json
USER, PWD = os.getenv("RMQ_USER", "svc_saga"), os.environ["RMQ_PASS_SAGA"]
def log_s(cur, sid, paso, res, det):
    q = "INSERT INTO saga.pasos_log (saga_id,paso,resultado,detalle) VALUES (%s,%s,%s,%s::jsonb);"
    cur.execute(q, (sid, paso, res, json.dumps(det)))
def pub_m(pub_ch, ex, rk, pid, puid, data, sid, tag):
    ev = make_event(rk, pid, puid, data, message_id=det_uuid(f"{sid}:{tag}"))
    publish_json(pub_ch, ex, rk, ev)
def upd(cur, sid, est, paso, from_est, extra=""):
    q = f"UPDATE saga.instancias SET estado=%s,paso_actual=%s{extra},actualizado_en=now() WHERE saga_id=%s AND estado=%s;"
    cur.execute(q, (est, paso, sid, from_est))
    return cur.rowcount == 1
def handle(cur, pub_ch, ev):
    et, pid = ev["event_type"], int(ev["pedido_id"])
    puid = ev.get("correlation_id", str(pid))
    data = dict(ev.get("data") or {})
    sid = data.get("saga_id") or det_uuid(f"saga:{pid}")
    data["saga_id"] = sid
    if et == "pedido.creado.v1":
        q = "INSERT INTO saga.instancias (saga_id,pedido_id,estado,paso_actual) VALUES (%s,%s,'RESERVANDO_CUPO','T2_RESERVAR_CUPO') ON CONFLICT (pedido_id) DO NOTHING;"
        cur.execute(q, (sid, pid))
        if cur.rowcount == 1:
            log_s(cur, sid, "T1_CREAR_PEDIDO", "OK", {"pedido_id": pid})
            pub_m(pub_ch, "saga.comandos", "credito.reservar", pid, puid, data, sid, "T2")
    elif et == "CupoReservado":
        if upd(cur, sid, "ASIGNANDO_VEHICULO", "T3_ASIGNAR_VEHICULO", "RESERVANDO_CUPO", ",cupo_reservado=true"):
            log_s(cur, sid, "T2_RESERVAR_CUPO", "OK", data)
            pub_m(pub_ch, "saga.comandos", "vehiculo.asignar", pid, puid, data, sid, "T3")
    elif et == "CupoNoDisponible":
        if upd(cur, sid, "CANCELADO", "C1_CANCELAR_PEDIDO", "RESERVANDO_CUPO", ",ultimo_error='CupoNoDisponible',finalizado_en=now()"):
            cur.execute("UPDATE public.pedidos SET estado='CANCELADO',actualizado=now() WHERE id=%s;", (pid,))
            log_s(cur, sid, "T2_RESERVAR_CUPO", "ERROR", {"motivo": "CupoNoDisponible"})
            log_s(cur, sid, "C1_CANCELAR_PEDIDO", "OK", {"pedido_id": pid})
            pub_m(pub_ch, "pedidos", "pedido.cancelado.v1", pid, puid, data, sid, "CANCEL")
    elif et == "VehiculoAsignado":
        vid = data.get("vehiculo_id")
        q = "UPDATE saga.instancias SET estado='CONFIRMADO',paso_actual='T4_CONFIRMAR_PEDIDO',vehiculo_id=%s,actualizado_en=now(),finalizado_en=now() WHERE saga_id=%s AND estado='ASIGNANDO_VEHICULO';"
        cur.execute(q, (vid, sid))
        if cur.rowcount == 1:
            cur.execute("UPDATE public.pedidos SET estado='CONFIRMADO',actualizado=now() WHERE id=%s;", (pid,))
            log_s(cur, sid, "T3_ASIGNAR_VEHICULO", "OK", {"vehiculo_id": vid})
            log_s(cur, sid, "T4_CONFIRMAR_PEDIDO", "OK", {"pedido_id": pid})
            pub_m(pub_ch, "pedidos", "pedido.confirmado.v1", pid, puid, data, sid, "CONFIRM")
    elif et == "VehiculoNoDisponible":
        if upd(cur, sid, "COMPENSANDO_VEHICULO", "C3_LIBERAR_VEHICULO", "ASIGNANDO_VEHICULO", ",ultimo_error='VehiculoNoDisponible'"):
            log_s(cur, sid, "T3_ASIGNAR_VEHICULO", "ERROR", {"motivo": "VehiculoNoDisponible"})
            pub_m(pub_ch, "saga.comandos", "vehiculo.liberar", pid, puid, data, sid, "C3")
    elif et == "VehiculoLiberado":
        if upd(cur, sid, "COMPENSANDO_CUPO", "C2_LIBERAR_CUPO", "COMPENSANDO_VEHICULO"):
            log_s(cur, sid, "C3_LIBERAR_VEHICULO", "OK", {"pedido_id": pid})
            pub_m(pub_ch, "saga.comandos", "credito.liberar", pid, puid, data, sid, "C2")
    elif et == "CupoLiberado":
        if upd(cur, sid, "CANCELADO", "C1_CANCELAR_PEDIDO", "COMPENSANDO_CUPO", ",cupo_reservado=false,finalizado_en=now()"):
            cur.execute("UPDATE public.pedidos SET estado='CANCELADO',actualizado=now() WHERE id=%s;", (pid,))
            log_s(cur, sid, "C2_LIBERAR_CUPO", "OK", {"pedido_id": pid})
            log_s(cur, sid, "C1_CANCELAR_PEDIDO", "OK", {"pedido_id": pid})
            pub_m(pub_ch, "pedidos", "pedido.cancelado.v1", pid, puid, data, sid, "CANCEL")
def main():
    db = None
    while True:
        conn = None
        try:
            conn = connect_rmq(USER, PWD)
            ch, pub_ch = conn.channel(), conn.channel()
            pub_ch.confirm_delivery()
            ch.basic_qos(prefetch_count=10)
            print("[SAGA] Escuchando q.saga.respuestas", flush=True)
            def on_msg(c, method, props, body):
                nonlocal db
                try:
                    ev = json.loads(body.decode())
                    mid = props.message_id or ev["message_id"]
                except Exception as e:
                    print(f"[SAGA] Invalido: {e}", flush=True)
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
                                handle(cur, pub_ch, ev)
                    c.basic_ack(method.delivery_tag)
                except Exception as e:
                    print(f"[SAGA] Error {mid}: {e}", flush=True)
                    try:
                        if db and not db.closed:
                            db.rollback()
                            db.close()
                    except Exception:
                        pass
                    db = None
                    c.basic_reject(method.delivery_tag, requeue=True)
                    time.sleep(0.5)
            ch.basic_consume(queue="q.saga.respuestas", on_message_callback=on_msg, auto_ack=False)
            ch.start_consuming()
        except Exception as e:
            print(f"[SAGA] Reconectando: {e}", flush=True)
            try:
                if conn and conn.is_open:
                    conn.close()
            except Exception:
                pass
            time.sleep(2)
if __name__ == "__main__":
    main()
