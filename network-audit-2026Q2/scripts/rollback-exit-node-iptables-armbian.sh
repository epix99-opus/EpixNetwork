#!/bin/bash
set -eu

# Rollback backup-gateway exit rules (NAT MIHOMO-EXIT + mangle TS-EXIT-UDP)

TAILSCALE_IF="${TAILSCALE_IF:-tailscale0}"
MANGLE_CHAIN="${MANGLE_CHAIN:-TS-EXIT-UDP}"

echo "=== Rolling back Tailscale exit rules (backup-gateway) ==="

iptables -t nat -D PREROUTING -i "${TAILSCALE_IF}" -j MIHOMO-EXIT 2>/dev/null || true
iptables -t nat -F MIHOMO-EXIT 2>/dev/null || true
iptables -t nat -X MIHOMO-EXIT 2>/dev/null || true

iptables -t mangle -D PREROUTING -i "${TAILSCALE_IF}" -j "${MANGLE_CHAIN}" 2>/dev/null || true
iptables -t mangle -F "${MANGLE_CHAIN}" 2>/dev/null || true
iptables -t mangle -X "${MANGLE_CHAIN}" 2>/dev/null || true

echo "=== Rollback completed ==="
iptables -t nat -L PREROUTING -n -v | head -15
