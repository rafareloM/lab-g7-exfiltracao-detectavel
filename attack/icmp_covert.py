#!/usr/bin/env python3
# =============================================================================
# G7 - Canal encoberto por ICMP (ICMP com payload)
# -----------------------------------------------------------------------------
# Envia echo-requests ICMP carregando "dados" no payload (como um ping -p, mas
# com payload grande e codificado). E um canal encoberto classico: a informacao
# viaja escondida dentro de pacotes ICMP, que costumam passar despercebidos.
#
# ESCOPO / ETICA:
#   - Alvo padrao: web-dmz (10.0.1.20), DENTRO da VPC -> encaminhado pelo
#     gateway (chain forward) -> inspecionado pelo Suricata.
#   - Intensidade MODERADA (vide limites do Learner Lab). Nao e um flood.
#   - Nunca aponte para fora da VPC.
#
# Requer root:  sudo python3 icmp_covert.py ...
# =============================================================================
import argparse
import os
import random
import sys
import time
from datetime import datetime, timezone

try:
    from scapy.all import IP, ICMP, Raw, send
except Exception as e:  # pragma: no cover
    print(f"[ERRO] scapy nao disponivel: {e}", file=sys.stderr)
    sys.exit(1)


def ts() -> str:
    return datetime.now(timezone.utc).astimezone().strftime("%Y-%m-%d %H:%M:%S%z")


def make_payload(seq: int, size: int, secret: str) -> bytes:
    """Payload = marcador + dados 'sensiveis' repetidos ate 'size' bytes."""
    head = f"G7-COVERT|seq={seq}|".encode()
    body = (secret.encode() * ((size // max(len(secret), 1)) + 1))
    return (head + body)[:size]


def main():
    ap = argparse.ArgumentParser(description="G7 canal encoberto ICMP")
    ap.add_argument("--target", default=os.environ.get("WEB", "10.0.1.20"),
                    help="IP de destino DENTRO da VPC (padrao: web-dmz 10.0.1.20)")
    ap.add_argument("--count", type=int, default=int(os.environ.get("ICMP_COUNT", "300")),
                    help="numero de pacotes ICMP")
    ap.add_argument("--rate", type=float, default=float(os.environ.get("ICMP_RATE", "30")),
                    help="pacotes por segundo (intensidade moderada)")
    ap.add_argument("--size", type=int, default=int(os.environ.get("ICMP_PAYLOAD", "180")),
                    help="bytes de payload por pacote")
    ap.add_argument("--secret", default="segredo-do-grupo-g7-exfiltracao-detectavel",
                    help="dados 'sensiveis' embutidos no payload")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    interval = 1.0 / args.rate if args.rate > 0 else 0
    print(f"[{ts()}] INICIO ICMP covert -> {args.target}  pacotes={args.count} "
          f"payload={args.size}B taxa={args.rate}/s")

    sent = 0
    for seq in range(args.count):
        payload = make_payload(seq, args.size, args.secret)
        # id ALEATORIO por pacote: cada echo-request vira um fluxo conntrack novo,
        # para o rate-limit do firewall avaliar TODOS (e nao colapsar num so fluxo).
        pkt = IP(dst=args.target) / ICMP(type=8, id=random.randint(1, 0xFFFF), seq=seq) / Raw(load=payload)
        if args.dry_run:
            print(f"  [{seq:04d}] icmp -> {args.target} dsize={len(payload)}")
        else:
            send(pkt, verbose=0)
        sent += 1
        if interval:
            time.sleep(interval)

    print(f"[{ts()}] FIM ICMP covert: {sent} pacotes enviados a {args.target}")
    print(f"[{ts()}] Dica: no gateway rode  sudo tail /var/log/suricata/fast.log")


if __name__ == "__main__":
    main()
