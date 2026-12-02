# Plano de estudo — Apresentar o G7 com maestria

> **Tema:** Canais de saída e exfiltração detectável · **MITRE** TA0010 (Exfiltration),
> técnicas T1048 / T1071.004 (DNS) / T1095 (ICMP) · **CWE-200**.
> **Apresentação:** 15 min + 5 min de arguição. Todos os integrantes precisam saber
> responder sobre **qualquer** parte.

> ⏱️ **A apresentação é hoje (02/12).** Se o lab ainda não rodou, a prioridade nº 1 é
> **gerar a evidência real** (rode `harness/run_all.sh` — ~20–30 min) antes de estudar o
> discurso. Sem a evidência dos três pontos você perde metade da nota (D2+D3 = 55 pts).

---

## 0. Ordem das próximas horas (se o tempo está curto)

1. **(40 min) Gerar evidência** — `cd harness && ./run_all.sh`. Ele sobe a infra, ataca,
   aplica a mitigação, re-ataca e **valida** que as evidências existem. Baixe
   `harness/evidence/`.
2. **(20 min) Colar as evidências nos slides** — substitua cada `[ PRINT ... ]` do deck
   pelos seus prints reais (fast.log, nft counters, dashboard Wazuh), com timestamp visível.
3. **(30 min) Ensaiar** o roteiro de 7 blocos (seção 3), cronometrando.
4. **(20 min) Decorar as respostas de arguição** (seção 4).
5. **Deixar a sessão do Learner Lab aberta e testada** para a demo ao vivo.

---

## 1. Os conceitos que você PRECISA dominar

Para cada item: saiba **definir em 1 frase**, **por que funciona** e **como aparece na defesa**.

### 1.1 Exfiltração e canal encoberto (covert channel)
- **O que é:** retirar dados de uma rede usando um canal que não foi feito para isso,
  escondendo a informação dentro de tráfego "legítimo".
- **Por que funciona:** DNS e ICMP quase sempre têm saída liberada e raramente são
  inspecionados no conteúdo; firewalls de porta não veem o que vai dentro.
- **MITRE:** TA0010 é a *tática* (Exfiltration). T1048 = Exfiltration Over Alternative
  Protocol; T1071.004 = C2/exfil sobre DNS; T1095 = protocolo non-application-layer (ICMP).

### 1.2 Túnel DNS (DNS tunneling)
- **Mecânica:** dados → base32 → viram **subdomínios** de um domínio base
  (`<dados>.s0001.exfil.lab.local`). Cada consulta carrega um pedaço. A resposta pode
  trazer dados de volta (aqui não precisamos disso).
- **Assinatura:** nomes de consulta **longos** (1º label > 50 chars), **alta entropia**,
  **alto volume** de consultas por origem.
- **No lab:** `dns_tunnel.py` (scapy, destino web-dmz, encaminhado) + `dns_tunnel_dig.sh`
  (resolver autorizado 10.0.0.2, realista).

### 1.3 Canal encoberto por ICMP
- **Mecânica:** o **payload** do echo-request (ICMP type 8) carrega os dados. Ping normal
  tem 56 bytes de payload; o nosso usa ~180 B codificados.
- **Assinatura:** `dsize > 100`, volume alto de echo-request por origem.
- **No lab:** `icmp_covert.py` (scapy).

### 1.4 Egress filtering (a mitigação)
- **Ideia:** controlar o que **sai**, não só o que entra. Princípio de **menor privilégio**.
- **Nossa regra (nftables, chain forward):** DNS só para o **resolver autorizado**
  (10.0.0.2); qualquer outro DNS → `DNS-EGRESS-DROP`. ICMP echo com **rate-limit**;
  excesso → `ICMP-RATE-DROP`. O DNS legítimo continua funcionando.
- **Por que é adequada:** corta o canal sem quebrar o tráfego normal, é barata e deixa
  **contador + log** (evidência de que funcionou).

---

## 2. A infraestrutura (saiba desenhar de cabeça)

Desenhe isto num quadro em 60 segundos: **estacao-lan → gateway → web-dmz**, com wazuh ao lado.

### 2.1 Rede (Parte 1)
- **VPC** `10.0.0.0/16`, 3 subnets na **us-east-1a**: WAN `.0.0/24`, DMZ `.1.0/24`, LAN `.2.0/24`.
- Só a **WAN** tem IP público e rota para o **Internet Gateway**. DMZ e LAN mandam
  **tudo** (0.0.0.0/0) para o **gateway Ubuntu** (ENIs `gw-dmz`/`gw-lan`).
- **Rotas /24** forçam até o tráfego DMZ↔LAN a passar pelo gateway (senão a rota `local`
  mataria a visibilidade). `source/dest check` **desligado** nas interfaces do gateway.
- **Security Groups** abertos dentro da VPC, fechados para a internet (só *My IP*). Quem
  filtra entre zonas é o **nftables**, não o SG — por isso o bloqueio aparece no log do gateway.

### 2.2 Gateway (Parte 2)
- **3 interfaces:** ens5 (WAN/.0.10), ens6 (DMZ/.1.10), ens7 (LAN/.2.10).
- **ip_forward=1** + **NAT (masquerade)** na saída WAN + **DNAT** (80→web, 8443→wazuh:443).
- **nftables**: chain `forward` (policy drop, aceita o que deve passar) + chain `ips`
  (prioridade 10) que entrega à **NFQUEUE 0**.
- **Suricata inline (IPS)**: lê a fila 0 (`-q 0`). `alert` = só alerta (IDS);
  `drop` = bloqueia (IPS). `bypass` deixa passar se o Suricata cair (fail-open).

### 2.3 Detecção e SIEM
- **3 pontos:** nftables (kernel log + contadores) · Suricata (fast.log / eve.json) ·
  Wazuh (dashboard :8443, correlação + Rule ID). WAF (BunkerWeb) é o 4º ponto, relevante
  para G4/G5, não para o G7.
- **Regras G7 do Suricata** (SID 1000010–1000013): DNS longo, alto volume DNS, ICMP
  dsize>100, alto volume ICMP.

### 2.4 Como o Terraform monta isso
- 4 instâncias; **user-data** configura cada uma no boot; reusa `vockey` e
  `LabInstanceProfile` (Learner Lab não cria IAM); acesso à estação por **SSM Session Manager**.
- Saiba dizer: "a infra é idempotente — `terraform apply` reconstrói o lab inteiro; a
  montagem não é avaliada, mas a reprodutibilidade nos salvou dentro das 4h do Learner Lab."

---

## 3. Roteiro da fala (15 min) — o que dizer em cada slide

| # | Slide | Tempo | Mensagem-chave (1 linha) |
|---|---|---|---|
| 1 | Capa | 0:30 | Quem somos, tema, TA0010/CWE-200, objetivo é ciclo ataque→detecção→mitigação |
| 2 | A vulnerabilidade | 2:00 | DNS/ICMP liberados viram canal; conteúdo esconde, padrão não |
| 3 | Como funciona | — | Mostrar a consulta DNS e o payload ICMP; as 3 assinaturas |
| 4 | O ataque no lab | 2:00 | Origem estação, caminho gateway, alvo in-VPC, **nada sai da VPC** |
| 5 | Demonstração | 5:00 | Rodar `run_attack.sh`, alertas "LAB G7" surgindo no fast.log |
| 6 | Três pontos | — | nftables + Suricata + Wazuh; `collect_evidence.sh` cruza tudo |
| 7 | Correlação | 2:00 | Mesmo pacote de 10.0.2.20, mesmo horário, nas 3 camadas |
| 8 | Mitigação | 2:00 | Política de saída nftables; contadores subindo = prova; legítimo intacto |
| 9 | Conclusão | 1:30 | Detectar padrão > esconder conteúdo; egress filtering de menor privilégio |
| 10 | Encerramento | — | Perguntas; ter o Learner Lab aberto |

**Divisão entre integrantes (sugestão):** 1 abre (1–4), 1 faz a demo ao vivo (5–7),
1 explica a mitigação (8), 1 conclui e conduz a arguição (9–10). **Mas todos estudam tudo.**

---

## 4. Arguição — perguntas prováveis e respostas

**A banca pode pedir para: localizar um alerta no dashboard, explicar uma linha do script,
ou justificar a mitigação.** Prepare estas:

1. **"Por que o alvo é o web-dmz e não a internet?"**
   Para ficar **dentro da VPC** (regra de ouro de escopo) e porque, sendo in-VPC, o tráfego
   é **encaminhado** pelo gateway e o Suricata (chain forward) o inspeciona. O resolver
   autorizado 10.0.0.2 também é in-VPC.

2. **"Onde exatamente o Suricata detecta o túnel DNS?"**
   Regra SID 1000010 (`dns.query` com pcre de nome > 50 chars) e 1000011 (threshold de
   volume por origem). Mostre a linha no `fast.log` e no `eve.json` (`event_type: dns`).

3. **"Explique a regra de mitigação."**
   `iifname LAN daddr 10.0.0.2 udp dport 53 accept` libera DNS ao resolver autorizado; a
   linha seguinte `... udp dport 53 log "DNS-EGRESS-DROP" drop` derruba e registra todo o
   resto; ICMP tem `limit rate 10/second` e o excesso cai como `ICMP-RATE-DROP`.

4. **"Como você PROVA que a mitigação funciona?"**
   Repeti o ataque com a política ativa: os **contadores** `DNS-EGRESS-DROP` e
   `ICMP-RATE-DROP` subiram (mostro no `nft list ruleset` / `verify_mitigation.sh`), e o
   DNS ao 10.0.0.2 continuou passando. Antes × depois.

5. **"Qual a diferença entre `alert` e `drop` no Suricata?"**
   `alert` gera evento (IDS); `drop` descarta o pacote (IPS inline via NFQUEUE). `bypass`
   evita que a rede caia se o Suricata parar.

6. **"Por que o firewall é nftables e não o Security Group?"**
   O SG é aplicado pela AWS na interface, antes do SO, e não loga por regra. O nftables
   roda no gateway, filtra entre zonas e **registra** cada bloqueio — é onde estudamos.

7. **"Isso é exfiltração real?"**
   Não: o "coletor" é o próprio gateway (adaptação da ficha). O foco é o **padrão e a
   detecção**, não tirar dados para fora — e nada deixa a VPC.

8. **"Riscos / classificação?"** CWE-200 (exposição de informação). Probabilidade alta
   (canais comuns, saída liberada por padrão), impacto alto (vazamento silencioso);
   mitigável com egress filtering — justifique numa matriz simples ou CVSS.

**Teste relâmpago (responda em voz alta):** O que é a NFQUEUE 0? Qual IP é a origem de
todos os ataques? Quantos pontos de evidência e quais? Qual SID detecta ICMP grande?
Qual o resolver autorizado e por quê? O que o `bypass` faz?

---

## 5. Checklist final antes de apresentar

- [ ] `harness/run_all.sh` rodou e imprimiu **PASS** (evidência validada).
- [ ] Prints reais colados no deck, **todos com timestamp e IP 10.0.2.20 visíveis**.
- [ ] Dashboard do Wazuh abre (`https://<IP-gateway>:8443`) e você sabe achar o alerta.
- [ ] Sessão do Learner Lab aberta e testada; `www.lab.local` no `hosts` atualizado.
- [ ] Cada integrante consegue explicar 1 linha de `dns_tunnel.py`, `icmp_covert.py` e da
      regra nftables.
- [ ] Pasta de evidências salva localmente (o Learner Lab apaga ao encerrar).
