#!/usr/bin/env bash
# =============================================================================
# G7 - Orquestrador do ataque (rode na estacao-lan, 10.0.2.20)
# -----------------------------------------------------------------------------
# Executa, com timestamps visiveis (requisito de evidencia), as fases:
#   1. Baseline
#   2. DNS tunneling via scapy  -> web-dmz (encaminhado, inspecionado)
#   3. DNS tunneling via dig    -> resolver autorizado 10.0.0.2 (realista)
#   4. Canal encoberto ICMP     -> web-dmz
# Cada fase e separada por uma pausa, para o Suricata/Wazuh registrarem padroes
# distintos. TUDO dentro da VPC do laboratorio.
#
# Uso:
#   sudo ./run_attack.sh              # fases 1-4
#   sudo PHASE=dns ./run_attack.sh    # so DNS
#   sudo PHASE=icmp ./run_attack.sh   # so ICMP
# =============================================================================
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=/dev/null
source "$HERE/env.sh"

if [ "$(id -u)" -ne 0 ]; then
  echo "Rode com sudo (scapy precisa de raw sockets): sudo $0" >&2
  exit 1
fi

PHASE="${PHASE:-all}"
PAUSE="${PAUSE:-20}"   # pausa entre fases (15-20s recomendado pela ficha G7)
STAMP="$(date '+%Y%m%d-%H%M%S')"
RUNLOG="${OUTDIR}/attack-${STAMP}.log"
mkdir -p "$OUTDIR"

banner() { echo; echo "########## [$(ts)] $* ##########" | tee -a "$RUNLOG"; }

{
banner "G7 ATTACK START  origem=$(hostname -I | awk '{print $1}')  alvo-padrao=$WEB"
echo "Parametros: DNS_COUNT=$DNS_COUNT DNS_RATE=$DNS_RATE ICMP_COUNT=$ICMP_COUNT ICMP_RATE=$ICMP_RATE ICMP_PAYLOAD=$ICMP_PAYLOAD"

if [ "$PHASE" = "all" ]; then
  banner "FASE 1 - Baseline"
  bash "$HERE/00-baseline.sh"
  sleep "$PAUSE"
fi

if [ "$PHASE" = "all" ] || [ "$PHASE" = "dns" ]; then
  banner "FASE 2 - DNS tunneling (scapy) -> $WEB:53  (padrao anomalo encaminhado)"
  python3 "$HERE/dns_tunnel.py" --target "$WEB" --count "$DNS_COUNT" --rate "$DNS_RATE"
  sleep "$PAUSE"

  banner "FASE 3 - DNS tunneling (dig) -> resolver autorizado $RESOLVER (realista)"
  bash "$HERE/dns_tunnel_dig.sh" "$DNS_COUNT" "$DNS_RATE"
  sleep "$PAUSE"
fi

if [ "$PHASE" = "all" ] || [ "$PHASE" = "icmp" ]; then
  banner "FASE 4 - Canal encoberto ICMP (scapy) -> $WEB"
  python3 "$HERE/icmp_covert.py" --target "$WEB" --count "$ICMP_COUNT" \
      --rate "$ICMP_RATE" --size "$ICMP_PAYLOAD"
  sleep "$PAUSE"
fi

banner "G7 ATTACK END"
echo "Log desta execucao: $RUNLOG"
echo ">>> Agora, NO GATEWAY, rode:  sudo /opt/lab-g7/collect_evidence.sh"
} | tee -a "$RUNLOG"
