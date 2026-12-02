#!/usr/bin/env bash
# =============================================================================
# 02 - Dispara o ataque na estacao-lan via SSM. Salva o stdout como evidencia.
# Uso: ./02_attack.sh <fase>     (ex.: antes | depois)
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh
source lib/ssm.sh
PHASE="${1:-antes}"
source "$EVID_DIR/ids.env" 2>/dev/null || die "Rode 01_deploy.sh primeiro (ids.env ausente)."
OUT="$EVID_DIR/$PHASE"; mkdir -p "$OUT"

info "FASE '$PHASE' - executando run_attack.sh na estacao ($EST_ID)..."
ssm_run "$EST_ID" 'cd /opt/lab-g7/attack && sudo ./run_attack.sh 2>&1' \
  | tee "$OUT/estacao_attack.txt"
info "Saida do ataque salva em $OUT/estacao_attack.txt"
