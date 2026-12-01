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

