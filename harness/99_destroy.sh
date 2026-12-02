#!/usr/bin/env bash
# =============================================================================
# 99 - Derruba toda a infra (terraform destroy). DESTRUTIVO.
# Exige --yes (ou FORCE=1) para evitar remocao acidental.
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh

if [ "${1:-}" != "--yes" ] && [ "${FORCE:-}" != "1" ]; then
  warn "Isto apaga a VPC e as 4 instancias do lab. Rode:  ./99_destroy.sh --yes"
  exit 2
fi
info "Salve suas evidencias antes! (em $EVID_DIR)"
terraform -chdir="$TF_DIR" destroy -input=false -auto-approve
info "Infra removida."
