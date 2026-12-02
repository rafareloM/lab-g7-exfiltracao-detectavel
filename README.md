# Lab G7 — Canais de saída e exfiltração detectável (CESAR School · Segurança em Rede)

Projeto Final 2026.2 · Grupo **G7** · MITRE **TA0010 (Exfiltration)** / **CWE-200**
Origem dos ataques: **estacao-lan (10.0.2.20)** → **gateway** (coletor/detector).

Este repositório sobe **todo o laboratório na AWS com Terraform** e automatiza a
**demonstração do ataque + detecção nos três pontos + mitigação testada**.

> ⚠️ **Escopo e ética.** Todos os ataques ficam **restritos à sua própria VPC**.
> O "coletor" do túnel é o **próprio gateway** (adaptação da ficha do G7): o foco é
> o **padrão de tráfego e a detecção**, não exfiltrar dados de verdade. Nunca aponte
> nenhuma ferramenta para fora da VPC (resolvers públicos, outros sites, colegas).

---

## 0. Reutilização rápida (para quem está clonando)

Este repositório **não contém credenciais nem estado do Terraform** — cada pessoa sobe
a infra na **sua própria** conta do Learner Lab. Passos mínimos:

```bash
git clone <este-repo> && cd lab-g7-aws

# 1) Credenciais do SEU Learner Lab em ~/.aws/credentials (AWS Details → AWS CLI)
# 2) Seu IP público:
cd terraform && cp terraform.tfvars.example terraform.tfvars
#    edite my_ip_cidr = "x.x.x.x/32"  (curl https://checkip.amazonaws.com)
terraform init && terraform apply

# 3) Demonstração + evidência (do diretório harness/, automatizado):
cd ../harness && ./run_all.sh        # sobe → ataca → mitiga → VERIFICA (espera PASS)
#    ou siga o roteiro manual da seção 4 deste README.

# 4) Ao terminar (destrói tudo):
cd ../harness && ./99_destroy.sh --yes
```

- **Caminho automatizado:** `harness/` (ver [`harness/AGENTS.md`](harness/AGENTS.md)) — um
  pipeline que sobe, ataca, mitiga e **valida** que a evidência funciona (critério PASS).
- **Caminho manual:** seções 3–4 abaixo, ideal para apresentar ao vivo com o professor.
- **Evidência de referência:** `harness/evidence/` traz a saída de uma execução real
  (os números dos slides). **Gere a sua** antes de validar — a sua é a que conta.

---

## 1. Mapa do laboratório

| Máquina | IP | Papel |
|---|---|---|
| gateway | 10.0.0.10 / 10.0.1.10 / 10.0.2.10 | Firewall (nftables), NAT, Suricata (IPS), agente Wazuh |
| web-dmz | 10.0.1.20 | DVWA + BunkerWeb; **destino in-VPC** do padrão anômalo |
| estacao-lan | 10.0.2.20 | **Origem de todos os ataques** |
| wazuh | 10.0.2.30 | SIEM (dashboard via `https://<IP-gateway>:8443`) |
| resolver | 10.0.0.2 | AmazonProvidedDNS — **resolver autorizado** (in-VPC) |

**Por que o alvo é o web-dmz (10.0.1.20)?** O tráfego LAN→DMZ é **encaminhado pelo
gateway** (chain `forward`), então o **Suricata o inspeciona** e a **política de saída
do nftables** se aplica. Assim os três pontos de evidência funcionam de ponta a ponta.
O `dns_tunnel_dig.sh` complementa consultando o **resolver autorizado 10.0.0.2** (padrão
realista de túnel pelo resolver legítimo).

---

## 2. Estrutura

```
lab-g7-aws/
├── terraform/              # Infra como código (rede + 4 instâncias + user-data)
│   ├── versions.tf  variables.tf  network.tf  security_groups.tf
│   ├── instances.tf  outputs.tf  terraform.tfvars.example
│   └── userdata/          # scripts de boot (gateway, web-dmz, estacao-lan, wazuh)
├── attack/                 # Scripts de ATAQUE (rodam na estacao-lan)
│   ├── env.sh  00-baseline.sh  run_attack.sh
│   ├── dns_tunnel.py  dns_tunnel_dig.sh  icmp_covert.py
├── gateway/                # Config do gateway
│   ├── nftables-base.conf  suricata-g7.rules  collect_evidence.sh
└── mitigation/             # MITIGAÇÃO (rodam no gateway)
    ├── nftables-g7-mitigated.conf  apply_mitigation.sh
    └── revert_mitigation.sh  verify_mitigation.sh
```

Os scripts de `attack/`, `gateway/` e `mitigation/` são **embutidos automaticamente**
nas instâncias pelo Terraform (via user-data), e ficam em `/opt/lab-g7/` dentro delas.

---

## 3. Subir a infra (Terraform)

### Pré-requisitos
- **AWS Academy Learner Lab** iniciado (bolinha verde) em **us-east-1**.
- Terraform ≥ 1.5 instalado na sua máquina.
- Credenciais do Learner Lab configuradas localmente — **NÃO cole chaves em lugar
  nenhum do código**. No Learner Lab: **AWS Details → AWS CLI**, copie o bloco e cole em
  `~/.aws/credentials` (Linux/macOS) ou `%UserProfile%\.aws\credentials` (Windows).
  Elas **expiram a cada sessão** — recopie quando reiniciar o lab.

### Passos
```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# edite my_ip_cidr com seu IP:  curl https://checkip.amazonaws.com  -> "x.x.x.x/32"
terraform init
terraform plan
terraform apply          # ~3-5 min; Wazuh leva mais ~5 min para o dashboard subir
```

Saídas úteis (`terraform output`): IP público do gateway, linha do `hosts`, URL do
Wazuh, e como acessar a estação.

> **Learner Lab:** não é possível criar IAM. O código **reutiliza** `vockey` e
> `LabInstanceProfile` (já existentes) — por isso o acesso à estação e ao web-dmz é
> pelo **Session Manager** (SSM), sem IP público.

---

## 4. Roteiro da demonstração (15 min)

Abra **dois terminais no gateway** (SSH) e **um na estação** (Session Manager).

### 4.0 Monitores no gateway (deixe abertos)
```bash
sudo tail -f /var/log/suricata/fast.log          # terminal A
sudo journalctl -k -f | grep -E "DROP|RATE"      # terminal B
```

### 4.1 FASE 1 — Ataque SEM mitigação (estado "antes")
Na **estação** (Session Manager → `sudo -i`):
```bash
cd /opt/lab-g7/attack
sudo ./run_attack.sh            # baseline + DNS tunnel (scapy+dig) + ICMP covert
```
Observe no gateway os alertas **`LAB G7 - ...`** aparecendo no `fast.log`.
Colete as evidências (no **gateway**):
```bash
sudo /opt/lab-g7/collect_evidence.sh     # gera /opt/lab-g7/evidence/gw-<timestamp>/
```

### 4.2 FASE 2 — Aplicar a mitigação (política de saída)
No **gateway**:
```bash
sudo /opt/lab-g7/mitigation/apply_mitigation.sh
```
Isso ativa, na chain `forward`, a política de saída do G7:
- DNS **só** para o resolver autorizado `10.0.0.2`; qualquer outro DNS → `DNS-EGRESS-DROP`.
- ICMP echo da LAN **rate-limited**; excesso → `ICMP-RATE-DROP`.

### 4.3 FASE 3 — Repetir o ataque (estado "depois")
Na **estação**, rode de novo:
```bash
cd /opt/lab-g7/attack && sudo ./run_attack.sh
```
No **gateway**, prove o bloqueio:
```bash
sudo /opt/lab-g7/mitigation/verify_mitigation.sh   # contadores DNS-EGRESS-DROP / ICMP-RATE-DROP > 0
sudo /opt/lab-g7/collect_evidence.sh               # evidências "depois"
```
O `dig` para `10.0.0.2` continua funcionando (autorizado) — mostrando que a mitigação
é **de menor privilégio**, não um bloqueio cego.

### 4.4 Correlação no Wazuh
`https://<IP-público-gateway>:8443` → **Threat Hunting / Security Events**,
filtre por `agent.name: gateway` e `data.src_ip: 10.0.2.20`. Mostre o mesmo evento
visto no **nftables**, no **Suricata** e no **Wazuh** (causa→efeito).

---

## 5. Onde cada evidência aparece (os 3 pontos)

| Ponto | Onde | O que mostrar |
|---|---|---|
| **Firewall (nftables)** | gateway, `nft list ruleset` + kernel log | Contadores `DNS-EGRESS-DROP` / `ICMP-RATE-DROP`; linhas `DROP` com `SRC=10.0.2.20` |
| **IDS/IPS (Suricata)** | gateway, `fast.log` / `eve.json` | Alertas `LAB G7` (SID 1000010–1000013): DNS longo, alto volume DNS, ICMP com payload |
| **SIEM (Wazuh)** | dashboard `:8443` | Correlação, Rule ID, timeline, filtro por `src_ip=10.0.2.20` |

Toda captura precisa de **timestamp visível**: os scripts já imprimem `date` em cada
fase. Rode `date` no terminal antes de cada print, como pede a rubrica.

---

## 6. Como isto atende à rubrica (D1–D5, 100 pts)

| Código | Critério | Como o projeto entrega |
|---|---|---|
| **D1 (25)** | Execução técnica | Scripts próprios comentados: `dns_tunnel.py`, `icmp_covert.py`, `dns_tunnel_dig.sh`, `run_attack.sh` |
| **D2 (30)** | Evidências e correlação | `collect_evidence.sh` cruza os 3 pontos com timestamp e Rule ID |
| **D3 (25)** | Risco e mitigação testada | Política de saída nftables **aplicada e comprovada** (contadores antes/depois) |
| **D4 (10)** | Conclusão e domínio | Seção de conclusão nos slides + domínio dos scripts |
| **D5 (10)** | Documentação | Este README + código comentado + referências |

---

## 7. Parâmetros e segurança operacional (Learner Lab)

- **Intensidade moderada** (padrão): DNS 200 consultas @20/s, ICMP 300 pacotes @30/s.
  Ajuste em `attack/env.sh` (`DNS_COUNT`, `ICMP_RATE`, etc.). **Não** faça flood forte —
  pode travar a instância e inviabilizar a evidência.
- A sessão do Learner Lab dura **4 h**. Faça o `apply`, rode a demo e **salve as
  evidências** (baixe `/opt/lab-g7/evidence/`) antes de encerrar.
- Ao final: `terraform destroy` (ou pare as instâncias). Discos continuam cobrando.
- Credenciais do lab expiram a cada sessão; o IP público do gateway **muda** a cada
  `Start Lab` — rode `terraform output` de novo e atualize a linha `www.lab.local` no
  seu `hosts`.

---

## 8. Solução de problemas

- **Instâncias sem internet / apt falha:** o gateway precisa estar roteando antes.
  Os user-data já têm retry; cheque `/var/log/lab-g7-userdata.log` em cada instância.
- **ens6/ens7 sem IP no gateway:** `ip -br addr`; se faltar, `sudo netplan apply`.
  Se os nomes forem diferentes de ens5/6/7, ajuste os `define` em `/etc/nftables.conf`.
- **Suricata não alerta:** confira `sudo systemctl status suricata` e
  `sudo tail /var/log/suricata/suricata.log` (deve mencionar NFQ, sem erro de regra).
- **Wazuh fora do ar:** leva ~5 min; `docker ps` em 10.0.2.30. Credenciais padrão
  `admin / SecretPassword` — **troque**.

## 9. Referências
- MITRE ATT&CK TA0010 (Exfiltration), T1048 / T1071.004 (DNS), T1095 (ICMP). CWE-200.
- Suricata, nftables, Wazuh, scapy — documentação oficial.
- Material das Partes 1 e 2 da disciplina (VPC/gateway/Suricata/BunkerWeb).
