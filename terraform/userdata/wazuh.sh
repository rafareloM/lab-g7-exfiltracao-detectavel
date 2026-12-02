#!/bin/bash
# =============================================================================
# user-data do WAZUH (10.0.2.30) - SIEM single-node via Docker.
# Dashboard em :443 (acessivel via DNAT 8443 do gateway).
# Credenciais padrao: admin / SecretPassword  (TROQUE depois!)
# Log: /var/log/lab-g7-userdata.log
# =============================================================================
set -x
exec > /var/log/lab-g7-userdata.log 2>&1
echo "[lab-g7] wazuh user-data INICIO $(date)"
export DEBIAN_FRONTEND=noninteractive

# espera NAT do gateway
for i in $(seq 1 60); do
  curl -s -m 5 https://checkip.amazonaws.com >/dev/null && break
  sleep 10
done

apt-get update -y
apt-get install -y docker.io docker-compose-v2 git
systemctl enable --now docker

# requisito do Wazuh indexer
sysctl -w vm.max_map_count=262144
echo 'vm.max_map_count=262144' > /etc/sysctl.d/99-wazuh.conf

cd /opt
git clone https://github.com/wazuh/wazuh-docker.git -b v4.9.2 || \
  git clone https://github.com/wazuh/wazuh-docker.git
cd wazuh-docker/single-node

# gera certificados e sobe a stack (indexer + manager + dashboard)
docker compose -f generate-indexer-certs.yml run --rm generator
docker compose up -d

echo "[lab-g7] wazuh user-data FIM $(date) - aguarde ~5 min pela stack subir"
