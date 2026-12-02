#!/usr/bin/env bash
# =============================================================================
# G7 - Prova de que a mitigacao funciona (rode NO GATEWAY).
# Mostra os contadores das regras de saida ANTES e DEPOIS de voce repetir o
# ataque na estacao. Chame uma vez, dispare o ataque, chame de novo.
# =============================================================================
set -u
echo "========= [$(date '+%F %T%z')] CONTADORES DA POLITICA DE SAIDA G7 ========="
sudo nft list chain inet filter forward 2>/dev/null | grep -E "RESOLVER|EGRESS|ICMP|counter|accept|drop" \
  | grep -E "DNS-EGRESS-DROP|ICMP-RATE-DROP|daddr 10.0.0.2|echo-request" || \
  echo "Politica de saida nao encontrada. Aplique antes: apply_mitigation.sh"
echo
echo "Linhas bloqueadas no kernel (ultimas 20):"
sudo journalctl -k --no-pager | grep -E "DNS-EGRESS-DROP|ICMP-RATE-DROP" | tail -20
echo
echo "Interpretacao:"
echo "  - DNS-EGRESS-DROP com contador > 0  => DNS para destino nao-autorizado foi bloqueado."
echo "  - ICMP-RATE-DROP  com contador > 0  => excesso de ICMP foi barrado pelo rate-limit."
echo "  - Regra 'daddr 10.0.0.2 ... accept'  => DNS legitimo ao resolver autorizado continua passando."
