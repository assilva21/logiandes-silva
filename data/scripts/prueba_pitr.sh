#!/usr/bin/env bash
set -euo pipefail

echo "Timestamp previo al error: $(date -u '+%Y-%m-%d %H:%M:%S+00')"

# Restauración PITR en directorio aislado sobre un nodo de recuperación
TARGET_TIME="${1:?Uso: ./prueba_pitr.sh 'YYYY-MM-DD HH:MM:SS+00'}"
RESTORE_DIR="/var/lib/postgresql/16/pitr_restore"

START_SEC=$(date +%s)
sudo -u postgres pgbackrest --stanza=logiandes \
  --pg1-path="$RESTORE_DIR" \
  --type=time \
  --target="$TARGET_TIME" \
  --target-action=promote \
  restore

END_SEC=$(date +%s)
echo "Restauración PITR completada en $((END_SEC - START_SEC)) segundos."