#!/usr/bin/env bash
# =============================================================================
# 04 - Aplica a mitigacao (politica de saida nftables) no gateway via SSM.
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh
source lib/ssm.sh
source "$EVID_DIR/ids.env" 2>/dev/null || die "Rode 01_deploy.sh primeiro."

info "Aplicando mitigacao no gateway ($GW_ID)..."
ssm_run "$GW_ID" 'sudo /opt/lab-g7/mitigation/apply_mitigation.sh 2>&1' \
  | tee "$EVID_DIR/mitigation_apply.txt"
info "Mitigacao aplicada."
