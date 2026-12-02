# G7 — Resumo das evidências coletadas (execução real)

**Data:** 2026-12-02 · **Conta AWS:** 882078001986 (voclabs/Learner Lab) ·
**Gateway público:** 3.216.90.43 · **Origem dos ataques:** estacao-lan 10.0.2.20
**Resultado do harness:** ✅ **PASS** (`harness/06_verify.sh`)

## Fase ANTES (sem mitigação) — detecção nos três pontos

**Suricata (IDS) — 46 alertas `LAB G7`, origem 10.0.2.20:**

| SID | Assinatura | Alertas |
|---|---|---|
| 1000010 | Possible DNS tunneling (long query name) | 20 |
| 1000011 | High rate of DNS queries (exfiltration) | 10 |
| 1000012 | ICMP with large payload (covert channel) | 4 |
| 1000013 | High rate of ICMP echo (covert/flood) | 12 |

- Suricata parseou **200 eventos DNS** (`event_type: dns`) do túnel para 10.0.1.20.
- Arquivo: `evidence/antes/gateway_evidence.txt` · `evidence/antes/estacao_attack.txt`

## Fase DEPOIS (com mitigação) — política de saída comprovada

**nftables (firewall) — contadores da chain forward:**

| Regra | packets |
|---|---|
| `DNS-EGRESS-DROP` (DNS p/ destino não-autorizado) | **200** |
| `ICMP-RATE-DROP` (excesso de ICMP echo) | **161** |

**Prova de menor privilégio** (`evidence/depois/legit_vs_blocked_dns.txt`):
- `dig @10.0.0.2 example.com` → **resolve** (104.20.23.154, 172.66.147.243) — legítimo intacto.
- `dig @10.0.1.20 example.com` → **timeout** — destino não-autorizado bloqueado.

- Arquivo: `evidence/depois/gateway_evidence.txt`

## Nota técnica (ótima para a arguição)

1. **Conntrack x rate-limit:** o `icmp_covert.py` passou a usar **id ICMP aleatório por
   pacote**; com id fixo, o conntrack colapsa tudo num só fluxo e o `ct established accept`
   do topo impede o rate-limit de contar. A política de saída também foi posta **antes** do
   fast-path de conntrack.
2. **Resolver da VPC (10.0.0.2):** a AWS **curto-circuita** o DNS para o `.2`; esse tráfego
   **não passa pelo gateway**, por isso não tem contador — e por isso o DNS legítimo segue
   funcionando mesmo com o filtro de saída ativo. O filtro barra o DNS dirigido a outros
   destinos (o túnel), que é o que realmente importa.

## O terceiro ponto (Wazuh)
Dashboard: `https://3.216.90.43:8443` (DNAT 8443 → wazuh:443). Filtrar por
`data.src_ip: 10.0.2.20`. O agente no gateway envia o `eve.json` do Suricata ao SIEM.
