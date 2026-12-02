#!/usr/bin/env bash
# =============================================================================
# G7 - Reverte para o ruleset BASE (sem a politica de saida). Util para
# demonstrar de novo o "antes" ou para voltar o lab ao estado da Parte 2.
# =============================================================================
set -euo pipefail
RULES="${1:-/opt/lab-g7/mitigation/nftables-base.conf}"
echo "[$(date '+%F %T%z')] Revertendo para base: $RULES"
sudo nft -c -f "$RULES"
sudo nft -f "$RULES"
echo "[$(date '+%F %T%z')] OK. Saida da LAN novamente liberada (estado 'antes')."
