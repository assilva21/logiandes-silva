\# Revisión AWS Well-Architected — LogiAndes (Línea Base)



Evaluación realizada sobre los cinco pilares fundamentales del AWS Well-Architected Framework para identificar riesgos altos (HRI) y medios (MRI) y asignar su mitigación a las tareas del curso.



| ID | Pilar | Hallazgo | Riesgo | Acción de mejora | Tarea en que se aborda |

| :--- | :--- | :--- | :--- | :--- | :--- |

| R-01 | Fiabilidad | Base de datos en instancia única sin réplica y respaldos en la misma región. | Alto (HRI) | Migrar a RDS PostgreSQL Multi-AZ y copiar snapshots automáticos a `us-west-2`. | Tarea 3 |

| R-02 | Fiabilidad | Despliegue en una sola Zona de Disponibilidad y balanceador sin redundancia. | Alto (HRI) | Implementar VPC en 2 AZs con subredes públicas/privadas, ALB y Auto Scaling Group. | Tarea 2 |

| R-03 | Seguridad | Uso de credenciales compartidas en TI y falta de cifrado estandarizado para LOPDP. | Alto (HRI) | Crear usuarios IAM individuales con MFA obligatorio, Secrets Manager y cifrado KMS en RDS/S3. | Tareas 2 y 4 |

| R-04 | Eficiencia del rendimiento | App de 650 conductores escribe GPS directo en PostgreSQL (\~43 eventos/s). | Alto (HRI) | Desacoplar ingesta con Amazon SQS y worker que inserte ubicaciones por lotes. | Tarea 3 |

| R-05 | Excelencia operativa | Despliegues manuales en servidores sin automatización ni IaC. | Alto (HRI) | Definir infraestructura en Terraform/CloudFormation y pipeline básico de CI/CD con GitHub Actions. | Tareas 2 y 4 |

| R-06 | Fiabilidad | Enlace VPN único hacia el WMS Oracle on-premise en Quito (SPOF físico remanente). | Medio (MRI) | Configurar doble túnel VPN con BGP y planificar segundo ISP en Quito. | Proyecto Final |

| R-07 | Optimización de costos | Riesgo de exceder US$ 8.000/mes por sobredimensionar servidores todo el año. | Medio (MRI) | Configurar AWS Budgets (alertas al 70 % y 90 %), Auto Scaling por demanda y evaluar Savings Plans. | Tarea 2 y Proyecto Final |

| R-08 | Seguridad | Falta de registros centralizados de auditoría exigidos por LOPDP. | Medio (MRI) | Habilitar AWS CloudTrail, VPC Flow Logs y retención de logs en S3 con ciclo de vida. | Tarea 4 |

## Actualización (Entregable 5)

Resumen de mejoras incorporadas con mensajería asíncrona (RabbitMQ 4.4.2 + microservicios en `lab-vm`) y nuevos hallazgos pendientes para un entorno productivo.

### Riesgos previos reforzados o mitigados
- **Fiabilidad — Desacoplamiento y tolerancia a fallos (refuerza R-01 y R-04):** Clúster RabbitMQ 4.4.2 de 3 nodos (`rmq-1`, `rmq-2`, `rmq-3`) con 19 colas de quórum (`durable=true`, `x-delivery-limit=3`, `x-overflow=reject-publish`). En pruebas, `svc-notificaciones-1` permaneció detenido `79 s` acumulando `773` mensajes en `q.notificaciones` sin pérdidas, y el clúster mantuvo quórum `2/3` al detener `rmq-2` antes de reincorporarse a `3/3` y drenar las colas no DLQ (`pendientes_no_dlq=0` a las `07:12:59 UTC`).
- **Fiabilidad — Integridad de mensajes y transacciones distribuidas:** Patrón *outbox* transaccional (`public.outbox`) con *publisher confirms*, consumidores idempotentes (`mensajes_procesados` y `uuid5` en SAGA), reintentos TTL (`5s`, `30s`, `120s`) y colas `.dlq`. Cero pérdida entre `public.pedidos` y `public.outbox` (`3,422` de `3,422` con `enviado_en IS NOT NULL`), carga sostenida de `3,000` peticiones HTTP `201` (`err=0`) y compensación en orden inverso validada (`C3 -> C2 -> C1` en el pedido `35`).
- **Seguridad — Cifrado en tránsito y mínimo privilegio (refuerza R-03):** Listeners TLS activos en los 3 nodos (`5671` `amqp/ssl`, `15671` `https`, `25672` clustering), sin AMQP plano (`5672`), usuario `guest` eliminado y 5 cuentas de servicio (`svc_pedidos`, `svc_rastreo`, `svc_facturacion`, `svc_notificaciones`, `svc_saga`) con permisos regex restringidos en `/logiandes`.
- **Excelencia operativa — Topología y esquemas como código (refuerza R-05):** Declaración reproducible en `messaging/definitions-topologia.json`, migración SQL idempotente (`messaging/sql/001_esquema_entregable5.sql`) y plantillas `.env.example` sin contraseñas reales.

### Nuevos hallazgos pendientes hacia producción

| ID | Pilar | Hallazgo | Riesgo | Acción de mejora |
| :--- | :--- | :--- | :--- | :--- |
| R-09 | Seguridad | La CA reutilizada de la Tarea 4 carece de extensión X.509 `Key Usage`; Python 3.13 activa `VERIFY_X509_STRICT` por defecto, obligando a desactivar esa bandera en `services/common.py`. | Medio (MRI) | Emitir una CA dedicada a mensajería con `basicConstraints=critical,CA:TRUE` y `keyUsage=critical,keyCertSign,cRLSign` para reactivar la verificación estricta. |
| R-10 | Eficiencia del rendimiento / Fiabilidad | En `lab-vm` (`1 vCPU`), una sola instancia de `svc-orquestador-saga` (y de cada worker) acumuló `1,772` mensajes en `q.saga.respuestas` al cierre inmediato de la carga (`rate=6.5/s`, `p95=4024.59 ms`). Además, el pool inicial de 10 conexiones de `pedidos` se saturó a `50 pedidos/s` (mitigado a `BoundedSemaphore(20)`). | Medio (MRI) | Escalar réplicas de `orquestador-saga` y workers, reemplazar el servidor de desarrollo de Flask por un servidor WSGI de producción (p. ej. Gunicorn) y asignar múltiples vCPU. |
| R-11 | Fiabilidad (consistencia de negocio) | `q.facturacion` está suscrita a `pedido.creado.v1`, por lo que puede emitir factura antes de una cancelación de SAGA (p. ej. el pedido `35` terminó `CANCELADO` en SAGA con factura `EMITIDA`). | Medio (MRI) | Suscribir `facturacion` a `pedido.confirmado.v1` o emitir una nota de crédito compensatoria ante `pedido.cancelado.v1`. |
| R-12 | Excelencia operativa (observabilidad) | El exportador `rabbitmq_prometheus` (`:15692`) solo expone métricas de las colas cuyo líder reside en ese nodo (tras rebalanceo, consultar solo `rmq-1` devolvió vacío para `.dlq`). | Medio (MRI) | Configurar Prometheus para hacer *scraping* simultáneo de los 3 nodos (`rmq-1`, `rmq-2`, `rmq-3`) y disparar alertas cuando cualquier `.dlq > 0`. |

