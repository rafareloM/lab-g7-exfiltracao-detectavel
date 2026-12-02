#!/usr/bin/env bash
# =============================================================================
# 00 - Pre-voo: ferramentas, credenciais e tfvars prontos?
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
source lib/common.sh

info "Checando ferramentas..."
need aws; need terraform
[ -n "$PYTHON" ] || die "Python funcional ausente (instale python3)."
info "Python: $PYTHON"

info "Checando credenciais do Learner Lab (STS)..."
ident=$(aws sts get-caller-identity --query 'Arn' --output text 2>/dev/null) \
  || die "Credenciais invalidas/expiradas. Copie de AWS Details -> AWS CLI para ~/.aws/credentials."
info "Autenticado como: $ident"
info "Regiao: $AWS_DEFAULT_REGION"

[ "$AWS_DEFAULT_REGION" = "us-east-1" ] || warn "Regiao != us-east-1 (o lab assume us-east-1)."

if [ ! -f "$TF_DIR/terraform.tfvars" ]; then
  die "Falta $TF_DIR/terraform.tfvars. Copie terraform.tfvars.example e defina my_ip_cidr."
fi
if ! grep -qE 'my_ip_cidr' "$TF_DIR/terraform.tfvars" || grep -q 'SEU.IP.PUBLICO' "$TF_DIR/terraform.tfvars"; then
  die "Defina my_ip_cidr em terraform.tfvars (ex.: \"$(curl -s https://checkip.amazonaws.com 2>/dev/null)/32\")."
fi

info "Pre-voo OK."
