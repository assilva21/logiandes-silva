\# ADR-0003: Modelo de despliegue Híbrido (AWS us-east-1 + On-Premise Quito)

Estado: Aceptado      Fecha: 2026-11-30



\## Contexto

LogiAndes opera en Ecuador, Perú y Colombia, mantiene un WMS Oracle on-premise en Quito y debe cumplir la LOPDP. AWS no tiene región física en Ecuador.



\## Alternativas consideradas

1\. 100 % Nube Pública (migrando WMS Oracle a AWS) — Ventajas: elimina enlaces VPN. Desventajas: alto riesgo operativo y costo de licenciamiento Oracle.

2\. Nube Híbrida (AWS us-east-1 + On-Premise Quito vía VPN) — Ventajas: `us-east-1` ofrece menores costos (\~30–40 % menos que São Paulo) y buena latencia (\~60–80 ms); mantiene estable el WMS local. Desventajas: dependencia del enlace VPN.



\## Decisión

Adoptaremos un modelo híbrido: plataforma web, APIs, colas y PostgreSQL en AWS (`us-east-1`, 2 AZs) conectados por AWS Site-to-Site VPN al WMS Oracle en Quito, cumpliendo LOPDP con TLS 1.2+, KMS e IAM.



\## Consecuencias

(+) Controla costos mensuales y evita una migración riesgosa del WMS Oracle.

(−) El enlace VPN hacia Quito requiere monitoreo y redundancia de ISP a futuro.



\## Cumplimiento

Se verificará mediante el despliegue en `us-east-1` (Tarea 2) y auditoría de cifrado/seguridad (Tarea 4).

## Actualización (Entregable 2 — 2026-12-01)
- **Subredes públicas Multi-AZ:** Se despliegan 2 subredes públicas (`10.0.1.0/24` y `10.0.2.0/24` en `us-east-1a` y `us-east-1b`) por requisito técnico del Application Load Balancer en AWS, además de 2 subredes privadas de aplicación (`10.0.10.0/24`, `10.0.11.0/24`) y 1 subred de datos aislada sin ruta a Internet (`10.0.20.0/24`).
- **Acceso endurecido:** Se adopta un Bastión en subred pública con SSH restringido a la IP `/32` del administrador y salto ProxyJump (`ssh -J`) hacia los nodos privados, deshabilitando `root` y contraseñas vía `cloud-init`.
- **Gestión IaC:** Toda la infraestructura se provisiona con OpenTofu usando estado remoto cifrado en Amazon S3 (`use_lockfile = true`).