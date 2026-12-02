#!/usr/bin/env bash
# =============================================================================
# 01 - Sobe a infra (terraform) e espera as instancias ficarem prontas (SSM +
# user-data concluido).
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh
source lib/ssm.sh

info "terraform init/apply em $TF_DIR ..."
terraform -chdir="$TF_DIR" init -input=false >/dev/null || die "terraform init falhou"
terraform -chdir="$TF_DIR" apply -input=false -auto-approve || die "terraform apply falhou"

GW_IP=$(terraform -chdir="$TF_DIR" output -raw gateway_public_ip 2>/dev/null)
info "Gateway publico: $GW_IP"
echo "$GW_IP" > "$EVID_DIR/gateway_public_ip.txt"

info "Resolvendo IDs das instancias (via terraform output, a prova de duplicatas)..."
GW_ID=$(terraform -chdir="$TF_DIR" output -raw gateway_id 2>/dev/null)
EST_ID=$(terraform -chdir="$TF_DIR" output -raw estacao_lan_id 2>/dev/null)
info "gateway   = $GW_ID"
info "estacao   = $EST_ID"
[ -n "$GW_ID" ] && [ "$GW_ID" != "None" ] || die "Nao achei o ID do gateway (terraform output)"
[ -n "$EST_ID" ] && [ "$EST_ID" != "None" ] || die "Nao achei o ID da estacao (terraform output)"

# persiste para os proximos passos
cat > "$EVID_DIR/ids.env" <<EOF
GW_ID=$GW_ID
EST_ID=$EST_ID
GW_IP=$GW_IP
EOF

info "Esperando SSM online (gateway)..."; ssm_wait_online "$GW_ID"  || die "gateway sem SSM"
info "Esperando SSM online (estacao)..."; ssm_wait_online "$EST_ID" || die "estacao sem SSM"

info "Esperando user-data concluir (pode levar varios minutos)..."
ssm_wait_userdata "$GW_ID"  "/opt/lab-g7/collect_evidence.sh"   120 || warn "gateway: user-data pode nao ter terminado"
ssm_wait_userdata "$EST_ID" "/opt/lab-g7/attack/run_attack.sh"  120 || warn "estacao: user-data pode nao ter terminado"

info "Checagem rapida: Suricata e nftables no gateway"
ssm_run "$GW_ID" 'systemctl is-active suricata nftables; echo "---"; nft list chain inet filter ips 2>/dev/null | head' \
  | tee "$EVID_DIR/gateway_services.txt"

info "Deploy concluido."
