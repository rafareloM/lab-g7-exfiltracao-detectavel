#!/usr/bin/env bash
# =============================================================================
# run_all - pipeline completo: sobe -> ataca -> coleta -> mitiga -> re-ataca ->
# coleta -> VERIFICA. Sai 0 (PASS) so se a evidencia funcional for comprovada.
# NAO derruba a infra (evidencias e demo continuam disponiveis). Use 99_destroy.sh.
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh

info "===================== G7 HARNESS: PIPELINE ====================="
./00_preflight.sh            || die "preflight falhou"
./01_deploy.sh               || die "deploy falhou"
info "Estabilizando servicos (30s)..."; sleep 30

info ">>> FASE ANTES (sem mitigacao)"
./02_attack.sh antes         || die "ataque (antes) falhou"
info "Aguardando IDS/SIEM registrarem (20s)..."; sleep 20
./03_collect.sh antes        || die "coleta (antes) falhou"

info ">>> APLICANDO MITIGACAO"
./04_mitigate.sh             || die "mitigacao falhou"
sleep 5

info ">>> FASE DEPOIS (com mitigacao)"
./02_attack.sh depois        || die "ataque (depois) falhou"
sleep 20
./03_collect.sh depois       || die "coleta (depois) falhou"

info ">>> VERIFICACAO DE EVIDENCIA"
set +e
./06_verify.sh
rc=$?
set -e 2>/dev/null || true

echo
info "Evidencias salvas em: $EVID_DIR"
info "Dashboard Wazuh: https://$(cat "$EVID_DIR/gateway_public_ip.txt" 2>/dev/null):8443"
info "Para derrubar tudo quando terminar: ./99_destroy.sh --yes"
exit $rc
