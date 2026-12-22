.PHONY: up test chaos load down

up:
@echo "Aplicando manifiestos base, escalado y observabilidad..."
kubectl apply -f k8s/
kubectl apply -f scaling/
kubectl apply -f observability/

test:
@echo "Prueba de humo sobre despliegues, pods y HPA"
kubectl -n logiandes get deploy,pods,svc
kubectl apply --dry-run=client -f scaling/03-hpa-api-pedidos.yaml

chaos:
@echo "Experimento de resiliencia RDA1 (consumidor facturacion)"
kubectl -n logiandes scale deploy/facturacion --replicas=0
sleep 5
kubectl -n logiandes scale deploy/facturacion --replicas=1
kubectl -n logiandes rollout status deploy/facturacion --timeout=120s

load:
@echo "Ejecutar k6 fuera del cluster (no dentro de lab-vm de 2 vCPUs)"
k6 run -e K6_PROFILE=rampa -e API=$(API) -e TOKEN=$(TOKEN) load/k6-profiles.js

down:
@echo "Limpieza de manifiestos de prueba"
kubectl delete -f scaling/ --ignore-not-found
kubectl delete -f observability/ --ignore-not-found
