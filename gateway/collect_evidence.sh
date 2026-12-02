#!/usr/bin/env bash
# =============================================================================
# G7 - Coleta de evidencias NO GATEWAY (os 3 pontos + timestamps)
# -----------------------------------------------------------------------------
# Gera uma pasta com timestamp contendo:
#   1. nftables: ruleset com contadores + linhas DROP do kernel
#   2. Suricata: fast.log + eventos DNS/ICMP do eve.json (com jq)
#   3. (info)   lembrete de onde ver o Wazuh
# Rode logo apos cada fase (antes e depois da mitigacao).
# =============================================================================
set -u
STAMP="$(date '+%Y%m%d-%H%M%S')"
DEST="/opt/lab-g7/evidence/gw-${STAMP}"
mkdir -p "$DEST"
EVE="/var/log/suricata/eve.json"

echo "=============================================================="
echo " G7 - COLETA DE EVIDENCIAS (gateway)   $(date '+%F %T%z')"
echo " Saida: $DEST"
echo "=============================================================="

# ---------- PONTO 1: FIREWALL (nftables) ----------
{
  echo "### DATA: $(date '+%F %T%z')"
  echo "### === nft list ruleset (com contadores) ==="
  sudo nft list ruleset
} > "$DEST/1-nftables-ruleset.txt" 2>&1

{
  echo "### Linhas de bloqueio no log do kernel (ultimas 80) - $(date '+%F %T%z')"
  sudo journalctl -k --no-pager | grep -E "DNS-EGRESS-DROP|ICMP-RATE-DROP|FWD-DROP|DMZ-LAN-DROP" | tail -80
} > "$DEST/1-kernel-drops.txt" 2>&1

# ---------- PONTO 2: IDS/IPS (Suricata) ----------
{
  echo "### fast.log (ultimas 120) - $(date '+%F %T%z')"
  sudo tail -120 /var/log/suricata/fast.log 2>/dev/null
} > "$DEST/2-suricata-fast.txt" 2>&1

if command -v jq >/dev/null 2>&1 && [ -r "$EVE" ]; then
  # Alertas G7 (sid 10000xx) com timestamp, origem e assinatura
  sudo jq -c 'select(.event_type=="alert" and (.alert.signature|test("LAB G7")))
    | {time:.timestamp, src:.src_ip, dst:.dst_ip, sid:.alert.signature_id, sig:.alert.signature}' \
    "$EVE" 2>/dev/null | tail -60 > "$DEST/2-suricata-alerts-g7.json"
  # Eventos DNS (nomes consultados) e ICMP
  sudo jq -c 'select(.event_type=="dns") | {time:.timestamp, src:.src_ip, q:.dns.rrname}' \
    "$EVE" 2>/dev/null | tail -60 > "$DEST/2-suricata-dns.json"
else
  echo "jq nao instalado ou eve.json sem leitura; use: sudo apt-get install -y jq" \
    > "$DEST/2-suricata-alerts-g7.json"
fi

# ---------- PONTO 3: SIEM (Wazuh) ----------
{
  echo "### Wazuh (SIEM) - $(date '+%F %T%z')"
  echo "Dashboard: https://<IP-publico-gateway>:8443  (DNAT 8443 -> 10.0.2.30:443)"
  echo "Filtre em Threat Hunting / Security Events por:"
  echo "  - agent.name = gateway"
  echo "  - data.src_ip = 10.0.2.20  (estacao-lan)"
  echo "  - rule.groups: suricata / ids"
  echo "Status do agente local:"
  sudo systemctl is-active wazuh-agent 2>/dev/null || echo "wazuh-agent nao instalado aqui"
} > "$DEST/3-wazuh-info.txt" 2>&1

echo
echo "Resumo rapido:"
echo "  DNS-EGRESS-DROP (contagem no kernel log): $(sudo journalctl -k --no-pager | grep -c DNS-EGRESS-DROP)"
echo "  ICMP-RATE-DROP  (contagem no kernel log): $(sudo journalctl -k --no-pager | grep -c ICMP-RATE-DROP)"
echo "  Alertas G7 no fast.log:                   $(sudo grep -c 'LAB G7' /var/log/suricata/fast.log 2>/dev/null || echo 0)"
echo
echo "Evidencias em: $DEST"
ls -l "$DEST"
