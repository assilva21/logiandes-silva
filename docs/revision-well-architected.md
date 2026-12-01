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

