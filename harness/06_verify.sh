#!/usr/bin/env bash
# =============================================================================
# 06 - Verifica que a EVIDENCIA FUNCIONA (assercoes sobre o que foi coletado).
# Le evidence/antes/* e evidence/depois/*. Sai 0 (PASS) so se o nucleo passar.
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh

A="$EVID_DIR/antes"
D="$EVID_DIR/depois"
pass=0; fail=0
ck()  { if eval "$2"; then echo "  [PASS] $1"; pass=$((pass+1)); return 0; else echo "  [FALHA] $1"; fail=$((fail+1)); return 1; fi; }

# extrai o 'packets N' do contador nft de uma regra que contem <prefixo>
nft_packets() { # $1=arquivo  $2=texto da regra
  grep -E "$2" "$1" 2>/dev/null | grep -oE 'packets [0-9]+' | grep -oE '[0-9]+' | sort -rn | head -1
}
gt0() { local n="${1:-0}"; [ -n "$n" ] && [ "$n" -gt 0 ] 2>/dev/null; }

echo "=============================================================="
echo " G7 - VERIFICACAO DE EVIDENCIA   $(c_ts)"
echo "=============================================================="

echo "[NUCLEO] Ataque e deteccao (fase ANTES)"
ck "Ataque executou na estacao"              'grep -q "G7 ATTACK END" "$A/estacao_attack.txt"'
ck "Suricata gerou alertas LAB G7"           'grep -q "LAB G7" "$A/gateway_evidence.txt"'

echo "[NUCLEO] Mitigacao comprovada (fase DEPOIS)"
dns_drop=$(nft_packets "$D/gateway_evidence.txt" "DNS-EGRESS-DROP")
icmp_drop=$(nft_packets "$D/gateway_evidence.txt" "ICMP-RATE-DROP")
ck "DNS para destino nao-autorizado bloqueado (counter>0)" 'gt0 "$dns_drop"'
ck "ICMP em excesso barrado pelo rate-limit (counter>0)"   'gt0 "$icmp_drop"'

echo "[INFO] Checagens complementares"
# DNS legitimo ao resolver da VPC (.2) e curto-circuitado pela AWS: NAO passa pelo
# gateway, logo nao tem contador - prova-se que ainda RESOLVE (retorna um IP).
ck "DNS legitimo ao 10.0.0.2 ainda resolve (bypassa o gateway)" \
   'grep -qE "^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+" "$D/legit_vs_blocked_dns.txt" 2>/dev/null' || true
ck "Pasta de evidencias dos 3 pontos presente (antes)"  'grep -q "EVIDENCE DIR" "$A/gateway_evidence.txt"' || true
ck "Pasta de evidencias dos 3 pontos presente (depois)" 'grep -q "EVIDENCE DIR" "$D/gateway_evidence.txt"' || true

echo "--------------------------------------------------------------"
echo "  DNS-EGRESS-DROP packets: ${dns_drop:-0} | ICMP-RATE-DROP packets: ${icmp_drop:-0}"
echo "  PASS=$pass  FALHA=$fail"
echo "--------------------------------------------------------------"

# nucleo = os 4 primeiros checks (ataque, alertas, dns-drop, icmp-drop)
if grep -q "G7 ATTACK END" "$A/estacao_attack.txt" 2>/dev/null \
   && grep -q "LAB G7" "$A/gateway_evidence.txt" 2>/dev/null \
   && gt0 "$dns_drop" && gt0 "$icmp_drop"; then
  echo "RESULTADO: PASS - evidencia funcional (ataque detectado + mitigacao comprovada)."
  exit 0
else
  echo "RESULTADO: FALHA - revise os logs em $EVID_DIR. Veja AGENTS.md secao 'Troubleshooting'."
  exit 1
fi
