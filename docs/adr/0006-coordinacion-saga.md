# ADR-0006: Coordinación de transacciones distribuidas mediante SAGA orquestada

- **Estado:** Aceptado (Entregable 5)
- **Contexto:** Al crear un pedido en LogiAndes intervienen la persistencia local (`public.pedidos` + `public.outbox`), la reserva de cupo de crédito y la asignación de vehículo. Un commit distribuido 2PC entre microservicios y colas degradaría disponibilidad y acoplaría los servicios.

## Decisión
Se implementa una **SAGA orquestada** (según la clasificación de Ford et al.) usando RabbitMQ 4.4.2 con colas de quórum (`durable=true`, `x-delivery-limit=3`, `x-overflow=reject-publish`), `publisher confirms` y almacenamiento idempotente en PostgreSQL 16 (`saga.instancias`, `saga.cupos_credito`, `saga.vehiculos_asignados`, `saga.pasos_log` y `saga.mensajes_procesados`).

- **Flujo exitoso:** `T1 Crear pedido` -> `T2 Reservar cupo` -> `T3 Asignar vehículo` -> `T4 Confirmar pedido` (`CONFIRMADO`).
- **Flujo de compensación (orden inverso ante `VehiculoNoDisponible`):** `C3 Liberar vehículo` -> `C2 Liberar cupo` -> `C1 Cancelar pedido` (`CANCELADO`).
- **Idempotencia:** `message_id` deterministas (`uuid5`) verificados en `saga.mensajes_procesados` dentro de la misma transacción que cada cambio de estado.
- **Desacoplamiento:** los dominios `rastreo`, `facturacion` y `notificaciones` consumen eventos de dominio (`pedido.creado.v1`, `pedido.confirmado.v1`, `pedido.cancelado.v1`) con reintentos TTL (`5s`, `30s`, `120s`) y colas de mensajes muertos (`*.dlq`).

## Compromisos (Trade-offs)
- **Frente a coreografía:**
  - *Acoplamiento:* concentra el flujo en `orquestador-saga`, lo que simplifica la trazabilidad en `saga.pasos_log` a costa de un punto lógico de coordinación (que debe escalarse en producción).
  - *Manejo de errores:* facilita las compensaciones en orden inverso y evita estados implícitos repartidos entre múltiples consumidores.
  - *Escalabilidad:* en las pruebas sobre `lab-vm` (`1 vCPU`), una sola instancia de `orquestador-saga` fue el cuello de botella al drenar `q.saga.respuestas` (`1,772` mensajes pendientes al cierre inmediato de la carga, drenados a `0` a las `07:12:59 UTC`). En producción se requiere escalar réplicas del orquestador y workers.
- **Consistencia eventual entre dominios:** `facturacion` suscrita a `pedido.creado.v1` puede emitir factura antes de una cancelación de SAGA (p. ej., pedido `35`); en producción se debe migrar la suscripción a `pedido.confirmado.v1` o emitir nota de crédito ante `pedido.cancelado.v1`.

## Evidencia de validación (`lab-vm`, Docker Compose)
- **Carga sostenida:** `3,000` peticiones HTTP `201` (`err=0`) a tasa configurada de `10 pedidos/s` durante `300 s` (`dur=461.1 s`, `rate=6.5/s`, `p50=2072.4 ms`, `p95=4024.59 ms`, `max=6609.49 ms`).
- **Tolerancia a caída de consumidor (`svc-notificaciones-1`):** detenido `79 s`; `q.notificaciones` retuvo `773` mensajes (`consumers=0`) y los drenó tras reiniciar.
- **Tolerancia a caída de nodo (`rmq-2`):** quórum mantenido en `2/3` (`rmq-1`, `rmq-3`) sin alarmas ni pérdida de datos; reincorporación completa a `3/3` y drenaje final `pendientes_no_dlq=0`.
- **Deuda técnica TLS:** Python 3.13 activa `VERIFY_X509_STRICT` y exige extensión `Key Usage` en la CA. Para producción se emitirá una CA dedicada a mensajería con `basicConstraints=critical,CA:TRUE` y `keyUsage=critical,keyCertSign,cRLSign`, eliminando el ajuste de `services/common.py`.
