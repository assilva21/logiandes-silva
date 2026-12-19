# LogiAndes — Arquitectura de Soluciones en la Nube

Repositorio del proyecto integrador **LogiAndes** (diseño e implementación progresiva en AWS).

## Estructura del repositorio
- `docs/arquitectura.md`: Documento base de arquitectura (Tarea 1).
- `docs/diagramas/workspace.dsl`: Diagramas C4 como código (Structurizr DSL).
- `docs/revision-well-architected.md`: Matriz de riesgos AWS Well-Architected.
- `docs/adr/`: Registros de Decisiones Arquitectónicas (ADR-0001 a ADR-0003).
- `infra/modules/network/`: Módulo IaC (OpenTofu) de VPC, subredes segmentadas y Security Groups.
- `infra/modules/compute/`: Módulo IaC de Bastión, nodos de aplicación redundantes y ALB.
- `infra/envs/dev/`: Composición del entorno `dev`, backend remoto en S3 y `cloud-init.yaml`.
- `docs/adr/0004-modo-de-replicacion.md`: Decisión sobre replicación síncrona vs. asíncrona en PostgreSQL.
- `data/`: Configuración de PostgreSQL 16 + Patroni + HAProxy, plantilla `pgBackRest`, scripts de carga/PITR y evidencias (Tarea 3).
- `docs/adr/0006-coordinacion-saga.md`: Decisión de coordinación distribuida mediante SAGA orquestada y compensaciones en orden inverso (Entregable 5).
- `messaging/`: Clúster RabbitMQ 4.4.2 (`docker-compose.messaging.yml`, `rabbitmq.conf`, `enabled_plugins`), topología declarada como código (`definitions-topologia.json`: 5 exchanges, 19 colas de quórum y 27 bindings), migración SQL (`sql/001_esquema_entregable5.sql`), certificados públicos y plantilla SAN (`certs/`), plantilla `.env.example` y evidencias de carga (`evidencias/`).
- `services/`: Microservicios en Python 3.13 (`Dockerfile`, `requirements.txt`, `common.py`, `docker-compose.services.yml`, `ca.crt`, `.env.example`) con la API `pedidos`, `relevo-outbox`, consumidores idempotentes (`rastreo`, `facturacion`, `notificaciones`), `orquestador-saga` y workers (`credito`, `vehiculos`).