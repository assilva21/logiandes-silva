# Experimentos de Resiliencia (Componente 4 - RDA1)

1. Caida de consumidor (facturacion): scale a 0, espera 5 s y scale a 1. RTO medido: 26 s (rollout) / 32 s totales.
2. Caida de pod de aplicacion (pedidos): delete pod y autorrecuperacion via ReplicaSet. RTO medido: 33 s (en 1 nodo no se ejecuta kubectl drain).
3. Caida de base de datos (postgres): delete pod y verificacion de persistencia del PVC pg-data (Bound, 1Gi). RTO medido: 22 s.
