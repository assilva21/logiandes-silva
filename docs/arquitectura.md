\# Arquitectura Inicial de LogiAndes (AWS)



\## 1. Resumen del caso y alcance

LogiAndes gestiona 40.000 envíos diarios en Ecuador, Perú y Colombia, con picos de ×3 (120.000 envíos/día) en Cyber Monday y Navidad. Opera 18 centros de distribución y 650 vehículos con GPS (\~43 eventos/s).



El objetivo es diseñar una arquitectura inicial realista en AWS (`us-east-1`) que cumpla el SLA contractual del 99,9 % en la API de seguimiento, respete la LOPDP de Ecuador, no supere los US$ 8.000/mes y sea operable por 6 personas en TI, manteniendo el WMS Oracle on-premise en Quito (arquitectura híbrida).



\## 2. Requisitos y características arquitectónicas priorizadas



| Prioridad | Característica | Origen (necesidad de negocio) | Explícita / implícita | Métrica | Objetivo |

| :--- | :--- | :--- | :--- | :--- | :--- |

| 1 (Prioritaria) | Disponibilidad | Contrato de API al 99,9 % y evitar caídas como las 4 h de Black Friday | Explícita | Solicitudes exitosas (no-5xx) / válidas | ≥ 99,9 % mensual |

| 2 (Prioritaria) | Escalabilidad / Elasticidad | Soportar picos ×3 en Cyber Monday y Navidad sin degradación | Explícita | Latencia P95 bajo carga ×3 y tiempo de escalado | P95 < 500 ms; escalado < 3 min |

| 3 (Prioritaria) | Seguridad y Cumplimiento | Cumplimiento LOPDP y eliminar credenciales compartidas | Explícita | % datos cifrados y accesos individuales | 100 % cifrado (TLS 1.2+ / KMS); 0 compartidas |

| 4 | Tolerancia a fallos / Recuperabilidad | Ausencia actual de DR y respaldos en la misma región | Implícita | RTO y RPO medidos en pruebas | RTO ≤ 30 min (críticos); RPO ≤ 5 min |

| 5 | Mantenibilidad / Operabilidad | Equipo de 6 personas en TI y despliegues manuales | Implícita | Despliegues automatizados y tasa de fallos | CI/CD; < 5 % fallos por cambio |

| 6 | Optimización de costos | Restricción presupuestaria estricta en la nube | Explícita | Gasto mensual facturado en AWS | ≤ US$ 8.000 / mes |



\## 3. Objetivos de servicio (SLI/SLO) y recuperación (RTO/RPO)



\*\*Disponibilidad compuesta (API):\*\* ALB (99,99 %) × Cómputo 2 AZs (99,99 %) × RDS Multi-AZ (99,95 %) ≈ \*\*99,93 %\*\* (coherente con el SLO de 99,9 %).



| Servicio / Almacén | SLI (fórmula) | SLO y ventana | Presupuesto de error | RTO | RPO |

| :--- | :--- | :--- | :--- | :--- | :--- |

| API de pedidos y seguimiento | Respuestas no-5xx con latencia < 400 ms / solicitudes válidas | 99,9 % · 30 días | ≈ 43,2 min / mes | ≤ 30 min | ≤ 5 min |

| Servicio de rastreo (Ingesta GPS) | Eventos GPS aceptados en cola sin error / total enviados | 99,5 % · 30 días | ≈ 3,6 h / mes | ≤ 1 hora | ≤ 15 min |

| Servicio de facturación (SRI) | Solicitudes de factura encoladas y procesadas / total | 99,5 % · 30 días | ≈ 3,6 h / mes | ≤ 2 horas | 0 (en cola) |

| Portal web | Páginas cargadas HTTP 200 en < 2 s / total visitas | 99,5 % · 30 días | ≈ 3,6 h / mes | ≤ 1 hora | N/A (estático) |

| Almacén: RDS PostgreSQL | Conexiones de lectura/escritura exitosas / intentos | 99,95 % · 30 días | ≈ 21,6 min / mes | ≤ 15 min | ≤ 5 min |

| Almacén: Datos de rastreo GPS | Escrituras de lotes confirmadas / total escrituras | 99,5 % · 30 días | ≈ 3,6 h / mes | ≤ 2 horas | ≤ 15 min |

| Almacén: Documentos (S3) | Solicitudes GET/PUT exitosas / total solicitudes | 99,9 % · 30 días | ≈ 43,2 min / mes | ≤ 1 hora | ≤ 15 min |



\## 4. Vistas de arquitectura (C4)

Ver código fuente en `docs/diagramas/workspace.dsl`.



\## 5. Revisión Well-Architected

Ver matriz completa de riesgos y acciones de mejora en `docs/revision-well-architected.md`.



\## 6. Decisiones arquitectónicas (ADR)

\- \[ADR-0001: Estilo arquitectónico](adr/0001-estilo-arquitectonico.md)

\- \[ADR-0002: Estrategia de recuperación](adr/0002-estrategia-de-recuperacion.md)

\- \[ADR-0003: Modelo de despliegue](adr/0003-modelo-de-despliegue.md)

