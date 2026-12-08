# ADR-0004: Modo de replicación híbrido (síncrono por quórum ANY 1 para pedidos y asíncrono por transacción para telemetría)
Estado: Aceptado      Fecha: 2026-12-07

## Contexto
En la Tarea 1 se definieron para la base transaccional de LogiAndes objetivos de RTO ≤ 15 min (≤ 30 min para la API), RPO ≤ 5 min y latencia p95 < 400 ms en la API. Al desplegar PostgreSQL 16 con Patroni en 3 nodos dentro de la subred de datos (`10.0.20.0/24`), es necesario decidir el modo de replicación equilibrando durabilidad y latencia.

## Alternativas consideradas
1. **Replicación asíncrona global (`synchronous_mode: false`)**
   - Ventajas: Menor latencia de escritura y continuidad de escritura incluso si caen ambas réplicas.
   - Desventajas: Ante una caída abrupta del primario (`kill -9`), se pueden perder transacciones confirmadas que aún no llegaron al WAL de la réplica (RPO > 0).
2. **Replicación síncrona estricta global (`ANY 1` en todas las transacciones)**
   - Ventajas: RPO = 0 ante caída del primario (al menos una réplica confirmó el WAL antes del ACK).
   - Desventajas: Mayor latencia de escritura (RTT de red + fsync en réplica); si caen todas las réplicas, las escrituras se bloquean.
3. **Replicación síncrona por quórum (`ANY 1`) con control por transacción (`synchronous_commit`)**
   - Ventajas: RPO = 0 para pedidos y facturación (`synchronous_commit = on`), mientras los lotes de telemetría GPS (~43 eventos/s, picos ×3) usan `SET LOCAL synchronous_commit = local` para minimizar latencia.
   - Desventajas: Exige disciplina en la capa de aplicación y operar 3 nodos (1 primario + 2 réplicas) para tolerar mantenimiento o fallos de una réplica sin detener escrituras.

## Decisión
Adoptaremos **replicación síncrona por quórum (`ANY 1`) en un clúster de 3 nodos con Patroni**, manteniendo `synchronous_commit = on` por defecto para operaciones transaccionales (pedidos, pagos, facturación) y `synchronous_commit = local` únicamente para la ingesta de telemetría GPS.

## Consecuencias
(+) Evita pérdida de pedidos confirmados (RPO = 0) ante la caída del primario, superando el objetivo de la Tarea 1.
(+) El incremento de latencia dentro de la misma VPC (usualmente pocos milisegundos) se mantiene muy por debajo del presupuesto de 400 ms de la API.
(−) Mayor costo de cómputo al requerir 3 nodos de base de datos en lugar de 2.

