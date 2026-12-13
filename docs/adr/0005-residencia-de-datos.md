# ADR-0005: Residencia de datos y custodia de claves
**Estado:** Aceptado | **Fecha:** 2026-12-13 | **Autor:** Abel Silva Platón

## Contexto e Inventario
LogiAndes gestiona datos personales y tributarios en Ecuador (LOPDP y SRI), requiriendo baja latencia en Quito y recuperación ante desastres (DR) fuera del sitio sin perder soberanía sobre las claves.

| Dato | Bucket | Clave KMS | Datos personales | Retención | Ubicación propuesta |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Guías y facturas | `documentos` | `clave-documentos-2` | Sí (RUC, nombre, dirección) | 7 años (SRI) | Quito (primario) + DR cifrado (`us-east-1`) |
| Fotos y firmas | `evidencias` | `clave-documentos-2` | Sí (firma, foto, GPS) | 2 años | Quito (primario) + DR cifrado (`us-east-1`) |
| Respaldos PostgreSQL | `pg-backups` | `clave-respaldos` | Sí (PII transaccional) | 2 full + WAL | Quito (primario) + Copia externa cifrada |

## Decisión y Alternativas
Se adopta un **esquema mixto con custodia local de claves (BYOK)**: los buckets residen en Quito sobre `pgsty/silo` (baja latencia y cumplimiento LOPDP) con réplica asíncrona cifrada en `us-east-1` para DR, manteniendo Vault y KES exclusivamente en Ecuador.
* **100 % Nube extranjera:** Mayor latencia (~90 ms) y transferencia internacional de datos sujeta a LOPDP.
* **100 % Local en Quito:** Cumple LOPDP, pero deja un punto único de falla geográfico ante sismos o cortes eléctricos.
* **Esquema mixto (Elegida):** Equilibra latencia, cumplimiento LOPDP y DR externo con claves soberanas.

## Consecuencias y Cumplimiento
* **Positivas (+):** Datos ilegibles fuera de Ecuador sin Vault local, baja latencia y continuidad ante desastres.
* **Negativas (-):** Requiere desellado controlado de Vault tras reinicios y gestión de certificados mTLS.
* **Cumplimiento:** Auditoría trimestral de IAM/versionado, `pgbackrest verify` mensual y rotación semestral de claves en KES.
