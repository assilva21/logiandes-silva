workspace "LogiAndes" "Arquitectura Evolucionada - Entregable 5" {
    model {
        cliente = person "Cliente corporativo / e-commerce" "Crea pedidos y consulta estados (120 e-commerce)."
        conductor = person "Conductor" "650 conductores que reportan ubicación GPS cada 15s y entregas."
        operador = person "Operador de despacho" "Asigna rutas y monitorea los 18 centros."

        wms = softwareSystem "WMS Oracle On-Premise (Quito)" "Gestiona inventario y despachos físicos." "External"
        sri = softwareSystem "SRI - Facturación Electrónica" "Validación tributaria de comprobantes." "External"
        pagos = softwareSystem "Pasarela de Pagos" "Procesa cobros de envíos." "External"
        mapas = softwareSystem "Proveedor de Mapas" "Cálculo de rutas y geocodificación." "External"

        logiandes = softwareSystem "Plataforma Logística LogiAndes" "Plataforma cloud / laboratorio Docker Compose (Entregable 5)." {
            portal = container "Portal Web" "Interfaz web clientes/operadores." "S3 + CloudFront [Diseño AWS]" "Redundant"
            alb = container "Balanceador de Carga" "Distribuye tráfico HTTPS y termina TLS." "AWS ALB Multi-AZ [Diseño AWS]" "Redundant"

            apiPedidos = container "API de Pedidos" "Recibe POST /pedidos y guarda pedido + evento en public.outbox en una transacción." "Python 3.13 / Flask (:8080)" "Service"
            relevoOutbox = container "Relevo Outbox" "Lee eventos pendientes en public.outbox y publica con publisher confirms." "Python 3.13 / pika (x1)" "Service"
            rmq = container "Clúster RabbitMQ (3 nodos)" "5 exchanges, 19 colas de quórum (durable=true), reintentos TTL (5s/30s/120s) y DLQ." "RabbitMQ 4.4.2 / Erlang 29.2 [rmq-1..3]" "Redundant"

            rastreo = container "Servicio de Rastreo" "Consume q.rastreo de forma idempotente y genera guías." "Python 3.13 / pika (x2 réplicas)" "Redundant"
            facturacion = container "Servicio de Facturación" "Consume q.facturacion de forma idempotente y emite facturas." "Python 3.13 / pika (x2 réplicas)" "Redundant"
            notificaciones = container "Servicio de Notificaciones" "Consume eventos creado/confirmado/cancelado de q.notificaciones." "Python 3.13 / pika (x1 réplica)" "Service"

            orquestadorSaga = container "Orquestador SAGA" "Coordina T1->T4 y compensaciones inversas C3->C2->C1." "Python 3.13 / pika (x1)" "Service"
            workerCredito = container "Worker de Crédito" "Ejecuta credito.reservar y credito.liberar." "Python 3.13 / pika (x1)" "Service"
            workerVehiculos = container "Worker de Vehículos" "Ejecuta vehiculo.asignar y vehiculo.liberar." "Python 3.13 / pika (x1)" "Service"

            db = container "Base de Datos Transaccional" "Esquemas public, rastreo, facturacion, notificaciones y saga (14 tablas)." "PostgreSQL 16 + Patroni + HAProxy (:5432)" "Redundant"
            almacenObj = container "Almacén de Objetos" "Buckets pg-backups, documentos y evidencias con SSE-KMS (Vault + KES)." "S3 compatible (EC:2) / TLS" "Redundant"
            vpn = container "Enlace VPN Site-to-Site" "Conecta la plataforma con Quito." "AWS VPN (1 ISP local) [SPOF]" "SPOF"
        }

        cliente -> logiandes "Crea pedidos y consulta estado" "HTTPS / REST"
        conductor -> logiandes "Reporta ubicación GPS y entregas" "HTTPS / MQTT"
        operador -> logiandes "Asigna rutas y gestiona despachos" "HTTPS"
        logiandes -> wms "Sincroniza órdenes de bodega" "VPN / TCP"
        logiandes -> sri "Emite comprobantes electrónicos" "HTTPS"
        logiandes -> pagos "Procesa cobros" "HTTPS / REST"
        logiandes -> mapas "Calcula rutas" "HTTPS / REST"

        cliente -> portal "Usa el portal web" "HTTPS"
        operador -> portal "Gestiona despachos" "HTTPS"
        portal -> alb "Consume APIs" "HTTPS / JSON"
        cliente -> alb "Integración 120 e-commerce" "HTTPS / REST"
        conductor -> alb "Envía ubicación y entregas" "HTTPS"
        alb -> apiPedidos "Enruta peticiones de pedidos" "HTTPS / JSON"

        apiPedidos -> db "Transacción atómica: pedidos + outbox" "SQL / TCP :5432"
        apiPedidos -> pagos "Solicita cobros (flujo objetivo)" "HTTPS"
        apiPedidos -> mapas "Consulta rutas (flujo objetivo)" "HTTPS"
        apiPedidos -> vpn "Sincroniza órdenes WMS (flujo objetivo)" "TCP / TLS"
        vpn -> wms "Enlace privado hacia Quito" "IPsec VPN"

        relevoOutbox -> db "Lee pendientes y marca enviado_en" "SQL / TCP :5432"
        relevoOutbox -> rmq "Publica pedido.creado.v1 (confirms)" "AMQP 0-9-1 / TLS :5671"

        rmq -> rastreo "Entrega desde q.rastreo" "AMQP / TLS :5671"
        rmq -> facturacion "Entrega desde q.facturacion" "AMQP / TLS :5671"
        rmq -> notificaciones "Entrega desde q.notificaciones" "AMQP / TLS :5671"
        rmq -> orquestadorSaga "Entrega desde q.saga.respuestas" "AMQP / TLS :5671"
        orquestadorSaga -> rmq "Publica comandos y eventos finales" "AMQP / TLS :5671"
        rmq -> workerCredito "Entrega desde q.credito.comandos" "AMQP / TLS :5671"
        workerCredito -> rmq "Publica respuestas en saga.respuestas" "AMQP / TLS :5671"
        rmq -> workerVehiculos "Entrega desde q.vehiculos.comandos" "AMQP / TLS :5671"
        workerVehiculos -> rmq "Publica respuestas en saga.respuestas" "AMQP / TLS :5671"

        rastreo -> db "Guarda guías idempotentes (rastreo.*)" "SQL / TCP :5432"
        facturacion -> db "Guarda facturas idempotentes (facturacion.*)" "SQL / TCP :5432"
        notificaciones -> db "Guarda avisos idempotentes (notificaciones.*)" "SQL / TCP :5432"
        orquestadorSaga -> db "Persiste estado en saga.* y public.pedidos" "SQL / TCP :5432"
        workerCredito -> db "Actualiza saga.cupos_credito" "SQL / TCP :5432"
        workerVehiculos -> db "Actualiza saga.vehiculos_asignados" "SQL / TCP :5432"

        facturacion -> sri "Emite comprobantes (flujo objetivo)" "HTTPS"
        facturacion -> almacenObj "Guarda XML/PDF (flujo objetivo)" "S3 / TLS"
        db -> almacenObj "Respaldos pgBackRest y WAL" "S3 / TLS"
    }

    views {
        systemContext logiandes "ContextoLogiAndes" "Diagrama de Contexto (C4 Nivel 1)" {
            include *
            autoLayout
        }
        container logiandes "ContenedoresLogiAndes" "Diagrama de Contenedores (C4 Nivel 2) - Entregable 5" {
            include *
            autoLayout
        }
        styles {
            element "External" {
                background #999999
                color #ffffff
            }
            element "Redundant" {
                background #1168bd
                color #ffffff
            }
            element "Service" {
                background #2d882d
                color #ffffff
            }
            element "SPOF" {
                background #d93025
                color #ffffff
            }
        }
    }
}