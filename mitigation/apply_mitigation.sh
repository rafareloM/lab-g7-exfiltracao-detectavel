#!/usr/bin/env bash
# =============================================================================
# G7 - Aplica a mitigacao (politica de saida) no gateway.
# =============================================================================
set -euo pipefail
RULES="${1:-/opt/lab-g7/mitigation/nftables-g7-mitigated.conf}"

echo "[$(date '+%F %T%z')] Validando sintaxe de $RULES ..."
sudo nft -c -f "$RULES"
echo "[$(date '+%F %T%z')] Aplicando mitigacao ..."
sudo nft -f "$RULES"
echo "[$(date '+%F %T%z')] OK. Regras de saida ativas. Contadores zerados:"
sudo nft list chain inet filter forward | grep -E "EGRESS|RATE|counter" || true
echo
echo ">>> Agora repita o ataque na estacao e rode collect_evidence.sh para comparar."
