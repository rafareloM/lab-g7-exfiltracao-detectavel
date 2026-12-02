#!/usr/bin/env bash
# =============================================================================
# G7 - Canais de saida e exfiltracao detectavel  (TA0010 / CWE-200)
# Variaveis de ambiente compartilhadas pelos scripts de ataque.
# Origem de TODOS os ataques: estacao-lan (10.0.2.20).
# Escopo: SOMENTE maquinas da propria VPC do laboratorio.
# =============================================================================

# Gateway (ponto de observacao / "coletor" do tunel, conforme adaptacao do G7)
export GW_LAN="${GW_LAN:-10.0.2.10}"      # IP do gateway na LAN (ens7)
export GW_WAN="${GW_WAN:-10.0.0.10}"      # IP do gateway na WAN (ens5)

# Resolver DNS AUTORIZADO (AmazonProvidedDNS, dentro da VPC) -> trafego legitimo
export RESOLVER="${RESOLVER:-10.0.0.2}"

# Destino in-VPC usado para o padrao anomalo (encaminhado pelo gateway ->
# inspecionado pelo Suricata na chain forward). NAO e um resolver real:
# serve so para gerar o PADRAO de trafego, nao ha exfiltracao de verdade.
export WEB="${WEB:-10.0.1.20}"            # web-dmz (encaminhado via gateway)

# Dominio base "exfiltrado" nos subdominios (ficticio, nunca resolve de fato)
export BASEDOMAIN="${BASEDOMAIN:-exfil.lab.local}"

# Parametros padrao de intensidade (MODERADA - respeita o Learner Lab)
export DNS_COUNT="${DNS_COUNT:-200}"      # nro de consultas DNS do tunel
export DNS_RATE="${DNS_RATE:-20}"         # consultas por segundo
export ICMP_COUNT="${ICMP_COUNT:-300}"    # nro de pacotes ICMP
export ICMP_RATE="${ICMP_RATE:-30}"       # pacotes por segundo
export ICMP_PAYLOAD="${ICMP_PAYLOAD:-180}" # bytes de payload por pacote ICMP

# Pasta de saida das evidencias geradas na estacao
export OUTDIR="${OUTDIR:-/opt/lab-g7/evidence}"
mkdir -p "$OUTDIR" 2>/dev/null || true

ts() { date '+%Y-%m-%d %H:%M:%S%z'; }
log() { echo "[$(ts)] $*"; }
