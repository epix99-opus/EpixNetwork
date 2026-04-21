#!/bin/bash
set -eu

# Rollback EpixNAS exit rules (NAT EXIT-NODE + nft TS-EXIT-UDP)

TAILSCALE_IF="${TAILSCALE_IF:-tailscale0}"
NFT_CHAIN="${NFT_CHAIN:-TS-EXIT-UDP}"

echo "=== Rolling back Tailscale exit rules (EpixNAS) ==="

iptables -t nat -D PREROUTING -i "${TAILSCALE_IF}" -j EXIT-NODE 2>/dev/null || true
iptables -t nat -F EXIT-NODE 2>/dev/null || true
iptables -t nat -X EXIT-NODE 2>/dev/null || true

h=$(nft -a list chain ip mangle PREROUTING 2>/dev/null | sed -n "/iifname \"${TAILSCALE_IF}\" jump ${NFT_CHAIN}/s/.*handle \\([0-9]*\\).*/\\1/p" | head -1)
if [ -n "${h:-}" ]; then
    nft delete rule ip mangle PREROUTING handle "$h" 2>/dev/null || true
fi
nft flush chain ip mangle "${NFT_CHAIN}" 2>/dev/null || true
nft delete chain ip mangle "${NFT_CHAIN}" 2>/dev/null || true

echo "=== Rollback completed ==="
iptables -t nat -L PREROUTING -n -v | head -15
