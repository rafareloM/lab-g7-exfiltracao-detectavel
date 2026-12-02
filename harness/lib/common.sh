#!/usr/bin/env bash
# =============================================================================
# Harness G7 - configuracao e utilidades comuns
# =============================================================================
set -uo pipefail

# Raiz do projeto (pasta lab-g7-aws)
HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$(cd "$HARNESS_DIR/.." && pwd)"
TF_DIR="$PROJECT_DIR/terraform"
EVID_DIR="$HARNESS_DIR/evidence"

export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-us-east-1}"
export AWS_PAGER=""   # nunca abrir pager interativo

# Tags Name das instancias (devem casar com o Terraform)
GW_NAME="gateway"
ESTACAO_NAME="estacao-lan"
WEB_NAME="web-dmz"
WAZUH_NAME="wazuh"

mkdir -p "$EVID_DIR" 2>/dev/null || true

c_ts() { date '+%Y-%m-%d %H:%M:%S%z'; }
info()  { echo "[$(c_ts)] [INFO]  $*"; }
warn()  { echo "[$(c_ts)] [WARN]  $*" >&2; }
err()   { echo "[$(c_ts)] [ERRO]  $*" >&2; }
die()   { err "$*"; exit 1; }

need() { command -v "$1" >/dev/null 2>&1 || die "Ferramenta ausente: $1"; }

# Detecta um Python que REALMENTE roda (no Windows, 'python3' pode ser o atalho
# falso da Microsoft Store; o real costuma ser 'python').
PYTHON=""
for _c in python python3 py; do
  if command -v "$_c" >/dev/null 2>&1 && "$_c" -c "pass" >/dev/null 2>&1; then PYTHON="$_c"; break; fi
done
[ -n "$PYTHON" ] || { echo "[ERRO] Nenhum Python funcional encontrado" >&2; }

# JSON seguro para --parameters do SSM (sem depender de jq)
_json_params() {
  # le o script da stdin e imprime {"commands":["..."],"executionTimeout":["3600"]}
  "$PYTHON" -c 'import json,sys; print(json.dumps({"commands":[sys.stdin.read()],"executionTimeout":["3600"]}))'
}
