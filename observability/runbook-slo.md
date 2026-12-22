# Runbook: Alertas por tasa de consumo de presupuesto de error (LogiAndes)

## 1. Verificacion inicial (primeros 2 minutos)
- Revisar estado de pods en logiandes: kubectl -n logiandes get pods -o wide
- Consultar logs correlacionados por trace_id en Loki/Grafana.

## 2. Diagnostico por sintoma
- Error 5xx alto / p95 > 400 ms: revisar hpa-api-pedidos y CPU/RAM del nodo.
- Cola RabbitMQ / DLQ creciendo: revisar ScaledObject de KEDA y estado de facturacion.
- Bloqueos WAF (403) / Rate limit (429): validar si el trafico es anomalo o cliente legitimo.

## 3. Mitigacion
- Si la falla es por despliegue reciente: kubectl -n logiandes rollout undo deploy/pedidos
- Si la JVM de Keycloak satura CPU en laboratorio: aislar a 0 replicas temporalmente.
