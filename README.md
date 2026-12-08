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