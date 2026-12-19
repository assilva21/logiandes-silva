-- Migración idempotente Entregable 5 (compatible con public.pedidos de Tarea 3)
ALTER TABLE public.pedidos
  ADD COLUMN IF NOT EXISTS pedido_uid uuid DEFAULT gen_random_uuid(),
  ADD COLUMN IF NOT EXISTS monto_centavos bigint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS actualizado timestamptz NOT NULL DEFAULT now();

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'pedidos_pedido_uid_key'
  ) THEN
    ALTER TABLE public.pedidos ADD CONSTRAINT pedidos_pedido_uid_key UNIQUE (pedido_uid);
  END IF;
END $$;
CREATE TABLE IF NOT EXISTS public.outbox (
  id bigserial PRIMARY KEY,
  message_id uuid NOT NULL UNIQUE,
  pedido_id integer NOT NULL REFERENCES public.pedidos(id),
  tipo_evento text NOT NULL,
  routing_key text NOT NULL,
  version text NOT NULL DEFAULT '1.0',
  payload jsonb NOT NULL,
  creado_en timestamptz NOT NULL DEFAULT now(),
  enviado_en timestamptz,
  intentos integer NOT NULL DEFAULT 0,
  ultimo_error text
);

CREATE INDEX IF NOT EXISTS idx_outbox_pendientes
  ON public.outbox (id)
  WHERE enviado_en IS NULL;
CREATE SCHEMA IF NOT EXISTS rastreo;
CREATE SCHEMA IF NOT EXISTS facturacion;
CREATE SCHEMA IF NOT EXISTS notificaciones;
CREATE SCHEMA IF NOT EXISTS saga;

CREATE TABLE IF NOT EXISTS rastreo.mensajes_procesados (
  message_id uuid PRIMARY KEY,
  tipo_evento text NOT NULL,
  procesado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS rastreo.envios (
  id bigserial PRIMARY KEY,
  pedido_id integer NOT NULL UNIQUE REFERENCES public.pedidos(id),
  guia text NOT NULL UNIQUE,
  estado text NOT NULL,
  vehiculo_id text,
  actualizado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS facturacion.mensajes_procesados (
  message_id uuid PRIMARY KEY,
  tipo_evento text NOT NULL,
  procesado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS facturacion.facturas (
  id bigserial PRIMARY KEY,
  pedido_id integer NOT NULL UNIQUE REFERENCES public.pedidos(id),
  monto_centavos bigint NOT NULL,
  estado text NOT NULL,
  emitida_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notificaciones.mensajes_procesados (
  message_id uuid PRIMARY KEY,
  tipo_evento text NOT NULL,
  procesado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notificaciones.envios_notificacion (
  id bigserial PRIMARY KEY,
  pedido_id integer NOT NULL REFERENCES public.pedidos(id),
  tipo_evento text NOT NULL,
  canal text NOT NULL,
  mensaje text NOT NULL,
  creada_en timestamptz NOT NULL DEFAULT now(),
  UNIQUE (pedido_id, tipo_evento, canal)
);
CREATE TABLE IF NOT EXISTS saga.mensajes_procesados (
  message_id uuid PRIMARY KEY,
  tipo_evento text NOT NULL,
  procesado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS saga.instancias (
  saga_id uuid PRIMARY KEY,
  pedido_id integer NOT NULL UNIQUE REFERENCES public.pedidos(id),
  estado text NOT NULL CHECK (
    estado IN (
      'INICIADA',
      'RESERVANDO_CUPO',
      'ASIGNANDO_VEHICULO',
      'COMPENSANDO_VEHICULO',
      'COMPENSANDO_CUPO',
      'CONFIRMADO',
      'CANCELADO'
    )
  ),
  paso_actual text NOT NULL,
  cupo_reservado boolean NOT NULL DEFAULT false,
  vehiculo_id text,
  ultimo_error text,
  iniciado_en timestamptz NOT NULL DEFAULT now(),
  actualizado_en timestamptz NOT NULL DEFAULT now(),
  finalizado_en timestamptz
);

CREATE TABLE IF NOT EXISTS saga.cupos_credito (
  pedido_id integer PRIMARY KEY REFERENCES public.pedidos(id),
  monto_centavos bigint NOT NULL,
  estado text NOT NULL CHECK (estado IN ('RESERVADO', 'LIBERADO')),
  actualizado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS saga.vehiculos_asignados (
  pedido_id integer PRIMARY KEY REFERENCES public.pedidos(id),
  vehiculo_id text NOT NULL,
  estado text NOT NULL CHECK (estado IN ('ASIGNADO', 'LIBERADO')),
  actualizado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS saga.pasos_log (
  id bigserial PRIMARY KEY,
  saga_id uuid NOT NULL REFERENCES saga.instancias(saga_id),
  paso text NOT NULL,
  resultado text NOT NULL,
  detalle jsonb,
  registrado_en timestamptz NOT NULL DEFAULT now()
);
