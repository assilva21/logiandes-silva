\# ADR-0001: Adoptar un Monolito Modular desacoplado con colas

Estado: Aceptado      Fecha: 2026-11-30



\## Contexto

LogiAndes cuenta con un equipo reducido de 6 personas en TI y necesita estabilizar su plataforma para cumplir un SLA del 99,9 %, absorber picos ×3 y procesar \~43 eventos/s de GPS sin bloquear la base de datos.



\## Alternativas consideradas

1\. Microservicios puros — Ventajas: escalado independiente por dominio. Desventajas: alta complejidad operativa difícil de sostener para 6 personas.

2\. Monolito Modular con colas asíncronas (SQS + Workers) — Ventajas: simple de desarrollar y operar; aísla cargas pesadas/inestables (GPS y SRI). Desventajas: los módulos de la API escalan juntos.



\## Decisión

Adoptaremos un Monolito Modular para la API principal (pedidos, seguimiento y despacho), complementado con colas Amazon SQS y workers ligeros para la ingesta GPS y la facturación con el SRI.



\## Consecuencias

(+) Operación sostenible para 6 personas; protege a PostgreSQL y aísla caídas del SRI.

(−) Si un módulo crece desproporcionadamente, requerirá refactorización futura.



\## Cumplimiento

Se verificará con revisiones de código en Git y pruebas de carga simulando picos ×3.

