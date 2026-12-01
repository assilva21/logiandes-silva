\# ADR-0002: Estrategia de DR basada en Multi-AZ y Backup \& Restore cross-region

Estado: Aceptado      Fecha: 2026-11-30



\## Contexto

LogiAndes carece de plan de DR y guarda respaldos en la misma región. El presupuesto máximo es US$ 8.000/mes y se requieren RTO ≤ 30 min y RPO ≤ 5 min para la capa transaccional.



\## Alternativas consideradas

1\. Activo-Activo Multi-Región — Ventajas: RTO/RPO cercanos a cero ante caída regional. Desventajas: duplica costos y complejidad de sincronización.

2\. Alta Disponibilidad Multi-AZ + Backup \& Restore cross-region — Ventajas: failover automático en 1–2 min ante fallas de zona/servidor y costo controlado. Desventajas: recuperación manual ante desastre total de región.



\## Decisión

Adoptaremos Alta Disponibilidad Multi-AZ en `us-east-1` para cómputo y RDS PostgreSQL, combinada con Backup \& Restore automatizado hacia la región secundaria `us-west-2`.



\## Consecuencias

(+) Cumple RTO ≤ 30 min y RPO ≤ 5 min dentro del presupuesto; respaldos seguros fuera de la región principal.

(−) RTO mayor (horas) solo en el escenario improbable de caída total de `us-east-1`.



\## Cumplimiento

Se verificará en las Tareas 2 y 3 ejecutando pruebas de failover en RDS Multi-AZ y restauración de snapshot en `us-west-2`.

