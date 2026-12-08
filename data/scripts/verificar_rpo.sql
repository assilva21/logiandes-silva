CREATE TABLE IF NOT EXISTS prueba_failover (
    id bigint PRIMARY KEY,
    creado timestamptz DEFAULT now()
);

-- Ejecutar tras la conmutación por error reemplazando :ULTIMO_ACK
-- Ejemplo: psql -v ULTIMO_ACK=1450 -f verificar_rpo.sql
SELECT
    :ULTIMO_ACK AS ultimo_id_confirmado,
    count(*) AS registros_presentes,
    :ULTIMO_ACK - count(*) AS escrituras_perdidas
FROM prueba_failover
WHERE id <= :ULTIMO_ACK;