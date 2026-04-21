#!/bin/bash
set -eu

# Exit node: tailscale0 -> mihomo (TCP REDIRECT + UDP TPROXY)
# backup-gateway (Armbian). Requires mihomo: redir-port + tproxy-port (e.g. 7892/7893).

REDIR_PORT="${REDIR_PORT:-7892}"
TPROXY_PORT="${TPROXY_PORT:-7893}"
TAILSCALE_IF="${TAILSCALE_IF:-tailscale0}"
VPS_IP="${VPS_IP:-85.239.237.72}"
# HY2 control/data; exclude so outbound from mihomo does not get re-captured.
HY2_PORT="${HY2_PORT:-8443}"
# VLESS Reality may be 2053 or 443 depending on sing-box listen — exclude both.
VLESS_TCP_PORTS="${VLESS_TCP_PORTS:-2053 443}"
FW_MARK="${FW_MARK:-1}"
ROUTE_TABLE="${ROUTE_TABLE:-100}"

MANGLE_CHAIN="TS-EXIT-UDP"

echo "=== Applying Tailscale exit rules -> mihomo (TCP redir ${REDIR_PORT}, UDP tproxy ${TPROXY_PORT}) ==="

if ! ss -tlnp | grep -q ":${REDIR_PORT} "; then
    echo "ERROR: mihomo redir-port ${REDIR_PORT} is not listening!"
    exit 1
fi
if ! ss -ulnp 2>/dev/null | grep -qE "[.:]${TPROXY_PORT}([[:space:]]|$)"; then
    echo "ERROR: mihomo tproxy-port ${TPROXY_PORT} is not listening!"
    echo "Add to config.yaml after redir-port: tproxy-port: ${TPROXY_PORT}"
    exit 1
fi

ensure_tproxy_route() {
    if ! ip rule show | grep -q 'fwmark 0x1'; then
        ip rule add fwmark "${FW_MARK}" table "${ROUTE_TABLE}"
    fi
    if ! ip route show table "${ROUTE_TABLE}" 2>/dev/null | grep -qE 'local default dev lo|local 0.0.0.0/0 dev lo'; then
        ip route add local 0.0.0.0/0 dev lo table "${ROUTE_TABLE}"
    fi
}

ensure_tproxy_route

# --- NAT: TCP -> redir (MIHOMO-EXIT) ---
iptables -t nat -N MIHOMO-EXIT 2>/dev/null || iptables -t nat -F MIHOMO-EXIT

iptables -t nat -A MIHOMO-EXIT -p tcp -d 127.0.0.0/8 -j RETURN
for p in ${VLESS_TCP_PORTS}; do
    iptables -t nat -A MIHOMO-EXIT -p tcp -d "${VPS_IP}" --dport "${p}" -j RETURN
done
iptables -t nat -A MIHOMO-EXIT -p udp -d "${VPS_IP}" --dport "${HY2_PORT}" -j RETURN

iptables -t nat -A MIHOMO-EXIT -d 100.64.0.0/10 -j RETURN
iptables -t nat -A MIHOMO-EXIT -d 192.168.0.0/16 -j RETURN
iptables -t nat -A MIHOMO-EXIT -d 172.16.0.0/12 -j RETURN
iptables -t nat -A MIHOMO-EXIT -d 10.0.0.0/8 -j RETURN

iptables -t nat -A MIHOMO-EXIT -p tcp -j REDIRECT --to-ports "${REDIR_PORT}"

iptables -t nat -D PREROUTING -i "${TAILSCALE_IF}" -j MIHOMO-EXIT 2>/dev/null || true
iptables -t nat -I PREROUTING 1 -i "${TAILSCALE_IF}" -j MIHOMO-EXIT

# --- Mangle: UDP -> TPROXY (Speedtest/QUIC/HY2 client-side) ---
iptables -t mangle -N "${MANGLE_CHAIN}" 2>/dev/null || iptables -t mangle -F "${MANGLE_CHAIN}"

iptables -t mangle -A "${MANGLE_CHAIN}" -p udp -d 127.0.0.0/8 -j RETURN
iptables -t mangle -A "${MANGLE_CHAIN}" -p udp -d "${VPS_IP}" --dport "${HY2_PORT}" -j RETURN
iptables -t mangle -A "${MANGLE_CHAIN}" -d 100.64.0.0/10 -j RETURN
iptables -t mangle -A "${MANGLE_CHAIN}" -d 192.168.0.0/16 -j RETURN
iptables -t mangle -A "${MANGLE_CHAIN}" -d 172.16.0.0/12 -j RETURN
iptables -t mangle -A "${MANGLE_CHAIN}" -d 10.0.0.0/8 -j RETURN
# Let NAT layer handle DNS redirect to clash DNS (1053) — avoid double capture
iptables -t mangle -A "${MANGLE_CHAIN}" -p udp --dport 53 -j RETURN

iptables -t mangle -A "${MANGLE_CHAIN}" -p udp -j TPROXY --on-port "${TPROXY_PORT}" --tproxy-mark "0x${FW_MARK}/0xffffffff"

iptables -t mangle -D PREROUTING -i "${TAILSCALE_IF}" -j "${MANGLE_CHAIN}" 2>/dev/null || true
iptables -t mangle -I PREROUTING 1 -i "${TAILSCALE_IF}" -j "${MANGLE_CHAIN}"

echo "=== Done ==="
echo "NAT MIHOMO-EXIT:"
iptables -t nat -L MIHOMO-EXIT -n -v
echo ""
echo "Mangle ${MANGLE_CHAIN}:"
iptables -t mangle -L "${MANGLE_CHAIN}" -n -v
echo ""
echo "ip rule / table ${ROUTE_TABLE}:"
ip rule show | grep -E "fwmark|lookup ${ROUTE_TABLE}" || true
ip route show table "${ROUTE_TABLE}" || true
