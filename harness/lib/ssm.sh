#!/usr/bin/env bash
# =============================================================================
# Harness G7 - helpers de SSM (executar comandos nas instancias sem IP publico)
# Requer: aws cli v2, python3. As instancias tem o agente SSM (Ubuntu 24.04) e o
# LabInstanceProfile, que da acesso ao SSM.
# =============================================================================

# ID da instancia running por tag Name
ssm_instance_id() {
  aws ec2 describe-instances \
    --filters "Name=tag:Name,Values=$1" "Name=instance-state-name,Values=running" \
    --query 'Reservations[0].Instances[0].InstanceId' --output text 2>/dev/null
}

# Espera o agente SSM ficar online para uma instancia (ate ~N*10s)
ssm_wait_online() {
  local iid="$1" tries="${2:-60}" i
  for ((i=1; i<=tries; i++)); do
    local n
    n=$(aws ssm describe-instance-information \
         --filters "Key=InstanceIds,Values=$iid" \
         --query 'length(InstanceInformationList)' --output text 2>/dev/null)
    [ "$n" = "1" ] && return 0
    sleep 10
  done
  return 1
}

# Executa um script shell (string) na instancia e imprime o stdout.
# Retorna 0 se Status=Success. stderr do comando vai para o stderr local.
# Uso: ssm_run <instance-id> 'comando(s) shell'
ssm_run() {
  local iid="$1" script="$2" cid st tmp pfile
  tmp="$(mktemp)"
  printf '%s' "$script" | _json_params > "$tmp"
  # AWS CLI e nativo do Windows: converte o caminho MSYS (/tmp/..) para Windows
  pfile="$tmp"
  command -v cygpath >/dev/null 2>&1 && pfile="$(cygpath -m "$tmp")"
  cid=$(aws ssm send-command \
          --instance-ids "$iid" \
          --document-name "AWS-RunShellScript" \
          --parameters "file://$pfile" \
          --query 'Command.CommandId' --output text 2>/dev/null)
  rm -f "$tmp"
  [ -n "$cid" ] && [ "$cid" != "None" ] || { err "send-command falhou (iid=$iid)"; return 2; }

  # poll ate terminar
  while :; do
    st=$(aws ssm get-command-invocation --command-id "$cid" --instance-id "$iid" \
          --query 'Status' --output text 2>/dev/null || echo "Pending")
    case "$st" in
      Success|Failed|Cancelled|TimedOut) break ;;
      *) sleep 5 ;;
    esac
  done

  aws ssm get-command-invocation --command-id "$cid" --instance-id "$iid" \
    --query 'StandardOutputContent' --output text 2>/dev/null
  aws ssm get-command-invocation --command-id "$cid" --instance-id "$iid" \
    --query 'StandardErrorContent' --output text 2>/dev/null >&2

  [ "$st" = "Success" ]
}

# Espera o user-data de uma instancia terminar (marcador "FIM" no log),
# conferindo tambem que os scripts do lab chegaram.
ssm_wait_userdata() {
  local iid="$1" marker="$2" tries="${3:-60}" i out
  for ((i=1; i<=tries; i++)); do
    out=$(ssm_run "$iid" "grep -q FIM /var/log/lab-g7-userdata.log 2>/dev/null && test -e $marker && echo READY || echo WAIT")
    if printf '%s' "$out" | grep -q READY; then return 0; fi
    sleep 15
  done
  return 1
}
