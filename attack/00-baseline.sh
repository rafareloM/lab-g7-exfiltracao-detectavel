#!/usr/bin/env bash
# =============================================================================
# G7 - Baseline (antes do ataque)
# Mede latencia/resolucao em condicoes normais, para comparar com o ataque e
# com a mitigacao. Rode na estacao-lan.
# =============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=/dev/null
[ -f "$HERE/env.sh" ] && source "$HERE/env.sh"

STAMP="$(date '+%Y%m%d-%H%M%S')"
DEST="${OUTDIR}/baseline-${STAMP}"
mkdir -p "$DEST"

echo "[$(ts)] Baseline -> $DEST"
{
  echo "=== DATA/HORA ==="; ts
  echo "=== ORIGEM (estacao-lan) ==="; hostname -I
  echo "=== PING baseline p/ web-dmz ($WEB) ==="
  ping -c 20 "$WEB" 2>&1 | tail -4
  echo "=== DIG baseline p/ resolver autorizado ($RESOLVER) ==="
  for h in example.com cesar.school checkip.amazonaws.com; do
    dig +stats @"$RESOLVER" "$h" A 2>&1 | grep -E "Query time|status:" | head -2
  done
} | tee "$DEST/baseline.txt"
echo "[$(ts)] Baseline salvo em $DEST/baseline.txt"
