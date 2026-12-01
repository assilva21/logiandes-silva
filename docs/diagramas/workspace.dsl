workspace "LogiAndes" "Arquitectura Inicial en AWS - Entregable 1" {
    model {
        cliente = person "Cliente corporativo / e-commerce" "Crea pedidos y consulta estados (120 e-commerce)."
        conductor = person "Conductor" "650 conductores que reportan ubicación GPS cada 15s y entregas."
        operador = person "Operador de despacho" "Asigna rutas y monitorea los 18 centros."

        wms = softwareSystem "WMS Oracle On-Premise (Quito)" "Gestiona inventario y despachos físicos." "External"
        sri = softwareSystem "SRI - Facturación Electrónica" "Validación tributaria de comprobantes." "External"
        pagos = softwareSystem "Pasarela de Pagos" "Procesa cobros de envíos." "External"
        mapas = softwareSystem "Proveedor de Mapas" "Cálculo de rutas y geocodificación." "External"

        logiandes = softwareSystem "Plataforma Logística LogiAndes" "Plataforma cloud en AWS." {
            portal = container "Portal Web" "Interfaz web clientes/operadores." "S3 + CloudFront [Redundante]" "Redundant"
            alb = container "Balanceador de Carga" "Distribuye tráfico HTTPS y termina TLS." "AWS ALB Multi-AZ [Redundante]" "Redundant"
            api = container "API Principal (Monolito Modular)" "Pedidos, seguimiento y despacho." "ECS/EC2 Auto Scaling 2 AZs [Redundante]" "Redundant"
            sqsGps = container "Cola de Ingesta GPS" "Amortigua ~43 eventos/s." "Amazon SQS [Redundante]" "Redundant"
            workerGps = container "Worker de Rastreo" "Inserta GPS por lotes en BD." "AWS Lambda / Worker [Redundante]" "Redundant"
            sqsSri = container "Cola de Facturación" "Desacopla caídas del SRI." "Amazon SQS [Redundante]" "Redundant"
            workerSri = container "Worker de Facturación" "Envía XML al SRI y guarda PDF." "AWS Lambda / Worker [Redundante]" "Redundant"
            db = container "Base de Datos Transaccional" "Pedidos, clientes e historial GPS." "RDS PostgreSQL Multi-AZ [Redundante]" "Redundant"
            s3Docs = container "Almacén de Documentos" "Facturas XML/PDF y pruebas de entrega." "Amazon S3 [Redundante]" "Redundant"
            vpn = container "Enlace VPN Site-to-Site" "Conecta AWS con Quito." "AWS VPN (1 ISP local) [SPOF]" "SPOF"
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
        conductor -> alb "Envía ubicación cada 15s" "HTTPS"
        alb -> api "Enruta peticiones de negocio" "HTTPS"
        alb -> sqsGps "Encola eventos GPS" "HTTPS"
        api -> db "Lee y escribe pedidos y estados" "SQL / TLS"
        api -> sqsSri "Encola solicitudes de facturación" "HTTPS / SDK"
        api -> vpn "Consulta y envía órdenes al WMS" "TCP / TLS"
        api -> pagos "Solicita cobros" "HTTPS"
        api -> mapas "Consulta rutas" "HTTPS"
        sqsGps -> workerGps "Entrega lotes de ubicaciones" "AWS SDK"
        workerGps -> db "Inserta telemetría en lotes" "SQL / TLS"
        sqsSri -> workerSri "Entrega facturas pendientes" "AWS SDK"
        workerSri -> sri "Envía comprobante" "HTTPS"
        workerSri -> s3Docs "Almacena XML y PDF" "HTTPS / SDK"
        workerSri -> db "Actualiza estado de factura" "SQL / TLS"
        vpn -> wms "Enlace privado hacia Quito" "IPsec VPN"
    }

    views {
        systemContext logiandes "ContextoLogiAndes" "Diagrama de Contexto (C4 Nivel 1)" {
            include *
            autoLayout
        }
        container logiandes "ContenedoresLogiAndes" "Diagrama de Contenedores (C4 Nivel 2)" {
            include *
            autoLayout
        }
        styles {
            element "External" { background #999999; color #ffffff }
            element "Redundant" { background #1168bd; color #ffffff }
            element "SPOF" { background #d93025; color #ffffff }
        }
    }
}