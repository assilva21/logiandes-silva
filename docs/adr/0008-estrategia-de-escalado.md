# ADR-0008: Estrategia de escalado automático con HPA, métricas personalizadas y KEDA

## Estado
Aceptado (21 de diciembre de 2026)

## Contexto
La plataforma LogiAndes requiere adaptar su capacidad ante variaciones de tráfico en la API `pedidos` y picos en las colas RabbitMQ de los consumidores asíncronos (`facturacion`, `notificaciones` y `rastreo`). El entorno de laboratorio (`lab-vm`) cuenta con 2 vCPUs y 5.8 Gi de RAM, lo que obliga a elegir políticas conservadoras y a evitar credenciales en texto plano.

## Decisión
1. **API síncrona (`pedidos`):** adoptar `HorizontalPodAutoscaler` (`autoscaling/v2`) con `minReplicas: 2` y `maxReplicas: 3`, combinando CPU por contenedor (`ContainerResource`, objetivo 60%) para excluir el sidecar `linkerd-proxy`, junto con la métrica personalizada `http_requests_per_second` (objetivo `AverageValue: 25`) expuesta vía Prometheus Adapter.
2. **Ventanas asimétricas:** configurar `scaleUp` rápido (`stabilizationWindowSeconds: 30`) y `scaleDown` conservador (`stabilizationWindowSeconds: 180`) para reducir oscilaciones.
3. **Consumidores asíncronos (KEDA):** utilizar `ScaledObject` con trigger `rabbitmq` (`QueueLength: 20`) y `TriggerAuthentication` referenciando el Secret `rabbitmq-creds`. `facturacion` y `notificaciones` escalan de 0 a 2 (`cooldownPeriod: 120`); `rastreo` mantiene mínimo 1 réplica de 1 a 2 (`cooldownPeriod: 180`).
4. **Sondas y recursos:** definir `requests`/`limits` acotados al entorno y sondas `startup`/`readiness` locales (`/healthz`) más `liveness` por proceso (`pgrep`).

## Consecuencias y limitaciones observadas
- Los manifiestos declarativos y `hpa-api-pedidos` quedaron validados con `kubectl apply --dry-run=client`.
- Durante las pruebas de carga en `lab-vm` (2 vCPUs), la JVM de Keycloak y la ejecución local de `k6` provocaron bloqueos del kernel (`soft lockup` y `rcu_preempt stall`), impidiendo completar los tres perfiles sin saturar el equipo. En entornos reales, el generador de carga debe ejecutarse fuera del clúster y el plano de identidad requiere recursos aislados.
