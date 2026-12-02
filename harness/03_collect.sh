#!/usr/bin/env bash
# =============================================================================
# 03 - Coleta as evidencias no gateway (3 pontos) via SSM e baixa o conteudo.
# Uso: ./03_collect.sh <fase>   (ex.: antes | depois)
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh
source lib/ssm.sh
PHASE="${1:-antes}"
source "$EVID_DIR/ids.env" 2>/dev/null || die "Rode 01_deploy.sh primeiro."
OUT="$EVID_DIR/$PHASE"; mkdir -p "$OUT"

info "FASE '$PHASE' - coletando evidencias no gateway ($GW_ID)..."
# roda o coletor e imprime o conteudo dos arquivos gerados (tails limitados)
read -r -d '' SCRIPT <<'EOS'
sudo /opt/lab-g7/collect_evidence.sh
D=$(ls -dt /opt/lab-g7/evidence/gw-* 2>/dev/null | head -1)
echo "=================== EVIDENCE DIR: $D ==================="
for f in "$D"/*; do
  echo "----------------------------------------- $f"
  sudo cat "$f"
  echo
done
echo "=================== nft counters (resumo) ==================="
sudo nft list chain inet filter forward 2>/dev/null | grep -E "EGRESS|RATE|daddr 10.0.0.2|counter" || true
EOS

ssm_run "$GW_ID" "$SCRIPT" | tee "$OUT/gateway_evidence.txt"
info "Evidencias da fase '$PHASE' em $OUT/gateway_evidence.txt"
