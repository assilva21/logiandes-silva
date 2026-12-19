import json, os, random, ssl, time, uuid
from datetime import datetime, timezone
import pika, psycopg2
DELAYS = ["5s", "30s", "120s"]
def now_iso():
    return datetime.now(timezone.utc).isoformat()
def det_uuid(seed):
    return str(uuid.uuid5(uuid.NAMESPACE_DNS, seed))
def get_attempts(props):
    return int((props.headers or {}).get("x-retry-count", 0))
def connect_db():
    return psycopg2.connect(
        host=os.environ["DB_HOST"], port=int(os.getenv("DB_PORT", "5432")),
        dbname=os.getenv("DB_NAME", "logiandes"), user=os.environ["DB_USER"],
        password=os.environ["DB_PASS"], sslmode=os.getenv("DB_SSLMODE", "prefer"),
        connect_timeout=5)
def connect_rmq(user, password):
    hosts = [h.strip() for h in os.getenv("RMQ_HOSTS", "rmq-1,rmq-2,rmq-3").split(",")]
    port = int(os.getenv("RMQ_PORT", "5671"))
    vhost, ca = os.getenv("RMQ_VHOST", "/logiandes"), os.getenv("CA_CERT", "/certs/ca.crt")
    creds = pika.PlainCredentials(user, password)
    def _ctx():
        c = ssl.create_default_context(cafile=ca)
        c.verify_flags &= ~getattr(ssl, "VERIFY_X509_STRICT", 0)
        return c
    params = [pika.ConnectionParameters(
        host=h, port=port, virtual_host=vhost, credentials=creds,
        ssl_options=pika.SSLOptions(_ctx(), server_hostname=h),
        heartbeat=30, blocked_connection_timeout=30, connection_attempts=2, retry_delay=1)
        for h in hosts]
    random.shuffle(params)
    while True:
        try: return pika.BlockingConnection(params)
        except Exception as e:
            print(f"[RMQ] Reintentando ({user}): {e}", flush=True)
            time.sleep(2)
def make_event(event_type, pedido_id, pedido_uid, data, message_id=None, version="1.0"):
    return {"message_id": message_id or str(uuid.uuid4()), "event_type": event_type, "version": version, "occurred_at": now_iso(), "correlation_id": str(pedido_uid), "pedido_id": pedido_id, "data": data}
def publish_json(ch, exchange, routing_key, payload, message_id=None, headers=None):
    mid = message_id or payload["message_id"]
    p = pika.BasicProperties(content_type="application/json", delivery_mode=2, message_id=str(mid), headers=headers or {})
    ch.basic_publish(exchange=exchange, routing_key=routing_key, body=json.dumps(payload).encode(), properties=p, mandatory=True)
def send_retry(ch, domain, body, props, attempt):
    rk = f"retry.{domain}.{DELAYS[attempt - 1]}"
    hdrs = {"x-retry-count": attempt, "x-original-domain": domain}
    p = pika.BasicProperties(content_type="application/json", delivery_mode=2, message_id=props.message_id, headers=hdrs)
    ch.basic_publish(exchange="pedidos.retry", routing_key=rk, body=body, properties=p, mandatory=True)
