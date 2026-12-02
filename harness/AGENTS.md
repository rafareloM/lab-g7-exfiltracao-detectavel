# Harness G7 — brief para um agente claude-code

Objetivo: **subir o laboratório, executar o ataque do G7, aplicar a mitigação e PROVAR
que a evidência funciona** (ataque detectado nos três pontos + mitigação com contador > 0).
Tudo de forma automatizada e reprodutível.

---

## Escopo e segurança (leia antes de rodar)

- **Autorização:** laboratório acadêmico (CESAR School, Segurança em Rede), conta AWS
  Academy **Learner Lab do próprio aluno**. Trabalho de defesa/detecção.
- **Regra de ouro:** todo tráfego de ataque fica **dentro da VPC do lab**. Os scripts já
  têm alvos in-VPC fixos (web-dmz 10.0.1.20, resolver autorizado 10.0.0.2). **Nunca**
  altere os alvos para IPs/hosts fora da VPC (resolvers públicos, outros sites, colegas) —
  isso viola a política da AWS e zera o trabalho.
- **Credenciais:** use as credenciais do Learner Lab já configuradas em `~/.aws/`.
  **Não** peça, cole ou imprima chaves. Elas expiram a cada sessão do lab.
- **Intensidade moderada** (padrão dos scripts). Não aumente para flood — pode travar a
  instância e inviabilizar a evidência.
- **Teardown** (`99_destroy.sh`) é destrutivo: só rode com `--yes` e **após** salvar as
  evidências.

---

## Pré-requisitos (na máquina onde o agente roda)

- `aws` CLI v2, `terraform` ≥ 1.5, `python3`, `bash`.
- Learner Lab **iniciado** (bolinha verde), região **us-east-1**.
- Credenciais em `~/.aws/credentials` (Learner Lab → AWS Details → AWS CLI).
- `terraform/terraform.tfvars` com `my_ip_cidr` preenchido
  (`curl https://checkip.amazonaws.com` + `/32`).

Deixe os scripts executáveis:
```bash
chmod +x harness/*.sh harness/lib/*.sh
```

---

## Como rodar (caminho feliz)

```bash
cd harness
./run_all.sh
```

O pipeline faz, em ordem: `00_preflight` → `01_deploy` (terraform + espera SSM/user-data)
→ `02_attack antes` → `03_collect antes` → `04_mitigate` → `02_attack depois`
→ `03_collect depois` → `06_verify`.

**Saída esperada no fim:** `RESULTADO: PASS` e código 0. As evidências ficam em
`harness/evidence/{antes,depois}/`.

Passos individuais (para depurar), na mesma ordem:
```bash
./00_preflight.sh
./01_deploy.sh
./02_attack.sh antes    && ./03_collect.sh antes
./04_mitigate.sh
./02_attack.sh depois   && ./03_collect.sh depois
./06_verify.sh
```

---

## O que o agente deve entregar

1. `harness/evidence/antes/` — ataque e os 3 pontos **sem** mitigação (alertas LAB G7).
2. `harness/evidence/depois/` — ataque e os 3 pontos **com** mitigação (contadores
   `DNS-EGRESS-DROP` / `ICMP-RATE-DROP` > 0; DNS legítimo ao 10.0.0.2 ainda passando).
3. `06_verify.sh` imprimindo **PASS**.
4. Um resumo (2–3 linhas) com os números: alertas gerados, `DNS-EGRESS-DROP` packets,
   `ICMP-RATE-DROP` packets, e a URL do dashboard Wazuh.

> Observação: os arquivos completos dos 3 pontos também ficam **nas instâncias** em
> `/opt/lab-g7/evidence/`. Para prints do relatório/slides, abra a estação/gateway pelo
> **Session Manager** e capture a tela com `date` visível, ou baixe a pasta.

---

## Critério de PASS (o que "evidência que funciona" significa aqui)

O núcleo precisa de TODOS:
- `G7 ATTACK END` presente em `evidence/antes/estacao_attack.txt` (ataque executou).
- `LAB G7` presente em `evidence/antes/gateway_evidence.txt` (Suricata detectou).
- `DNS-EGRESS-DROP` com `packets > 0` em `evidence/depois/gateway_evidence.txt`.
- `ICMP-RATE-DROP` com `packets > 0` em `evidence/depois/gateway_evidence.txt`.

Se algum falhar, `06_verify.sh` sai !=0 e aponta onde olhar.

---

## Troubleshooting (o agente deve tentar nesta ordem)

1. **`preflight` falha em credenciais** → reinicie o Learner Lab e recopie as credenciais.
2. **`01_deploy` trava esperando user-data** → via SSM, veja
   `sudo tail -50 /var/log/lab-g7-userdata.log` na instância; interfaces:
   `ip -br addr` (ens5/6/7 com IP?). Se nomes diferem, ajuste os `define` em
   `/etc/nftables.conf` e reaplique.
3. **Sem alertas `LAB G7` (antes)** → confira `systemctl status suricata` e
   `tail /var/log/suricata/suricata.log` (deve citar NFQ). Verifique que a chain `ips`
   existe: `nft list chain inet filter ips`. Dê mais tempo entre ataque e coleta.
4. **`DNS-EGRESS-DROP`/`ICMP-RATE-DROP` em 0 (depois)** → confirme que `04_mitigate`
   aplicou (`nft list chain inet filter forward` mostra as regras de saída) e **repita o
   ataque** antes de coletar de novo.
5. **Wazuh fora do ar** → leva ~5 min; `docker ps` em 10.0.2.30. Não é parte do núcleo do
   PASS, mas é o 3º ponto para o relatório — vale esperar.

---

## Mapa rápido

| Instância | Tag / IP | Papel no teste |
|---|---|---|
| gateway | `gateway` · .0.10/.1.10/.2.10 | nftables + Suricata; coleta das evidências |
| estacao-lan | `estacao-lan` · 10.0.2.20 | origem dos ataques (SSM) |
| web-dmz | `web-dmz` · 10.0.1.20 | alvo in-VPC (encaminhado) |
| wazuh | `wazuh` · 10.0.2.30 | SIEM (3º ponto), dashboard :8443 |

Acesso às instâncias sem IP público = **SSM Session Manager** (os scripts usam
`aws ssm send-command`).
