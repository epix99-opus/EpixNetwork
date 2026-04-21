#!/bin/bash
set -eu

# EpixNAS (OpenWrt/iStoreOS): tailscale0 -> clash-meta (TCP iptables REDIRECT + UDP nft TPROXY)
#
# OpenWrt 的 iptables-nft 不支持 TPROXY 的 --on-port，UDP 使用 nft 规则（需 kmod-nft-tproxy，一般已随系统）。
# Requires clash-meta: redir-port + tproxy-port (e.g. 7892/7893).

REDIR_PORT="${REDIR_PORT:-7892}"
TPROXY_PORT="${TPROXY_PORT:-7893}"
TAILSCALE_IF="${TAILSCALE_IF:-tailscale0}"
VPS_IP="${VPS_IP:-85.239.237.72}"
HY2_PORT="${HY2_PORT:-8443}"
VLESS_TCP_PORTS="${VLESS_TCP_PORTS:-443 2053}"
FW_MARK="${FW_MARK:-1}"
ROUTE_TABLE="${ROUTE_TABLE:-100}"

NFT_CHAIN="TS-EXIT-UDP"

echo "=== Applying Tailscale exit rules -> clash-meta (TCP redir ${REDIR_PORT}, UDP nft tproxy ${TPROXY_PORT}) ==="

udp_listening() {
    local port="$1"
    if command -v ss >/dev/null 2>&1; then
        ss -ulnp 2>/dev/null | grep -qE "[.:]${port}([[:space:]]|$)"
    else
        netstat -ulnp 2>/dev/null | grep -q "${port}"
    fi
}

tcp_redir_listening() {
    if command -v ss >/dev/null 2>&1; then
        ss -tlnp 2>/dev/null | grep -q ":${REDIR_PORT} "
    else
        netstat -tlnp 2>/dev/null | grep -q ":${REDIR_PORT} "
    fi
}

if ! tcp_redir_listening; then
    echo "ERROR: clash-meta redir-port ${REDIR_PORT} is not listening!"
    exit 1
fi
if ! udp_listening "${TPROXY_PORT}"; then
    echo "ERROR: clash-meta tproxy-port ${TPROXY_PORT} is not listening!"
    echo "Add to /root/config.yaml after redir-port: tproxy-port: ${TPROXY_PORT}"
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

# 清理历史上用 iptables-nft 创建但未完成的 mangle 链（避免与 nft 重复）
iptables -t mangle -D PREROUTING -i "${TAILSCALE_IF}" -j TS-EXIT-UDP 2>/dev/null || true
iptables -t mangle -F TS-EXIT-UDP 2>/dev/null || true
iptables -t mangle -X TS-EXIT-UDP 2>/dev/null || true

# --- NAT: TCP -> redir ---
iptables -t nat -N EXIT-NODE 2>/dev/null || iptables -t nat -F EXIT-NODE

iptables -t nat -A EXIT-NODE -p tcp -d 127.0.0.0/8 -j RETURN
for p in ${VLESS_TCP_PORTS}; do
    iptables -t nat -A EXIT-NODE -p tcp -d "${VPS_IP}" --dport "${p}" -j RETURN
done
iptables -t nat -A EXIT-NODE -p udp -d "${VPS_IP}" --dport "${HY2_PORT}" -j RETURN

iptables -t nat -A EXIT-NODE -d 100.64.0.0/10 -j RETURN
iptables -t nat -A EXIT-NODE -d 192.168.0.0/16 -j RETURN
iptables -t nat -A EXIT-NODE -d 172.16.0.0/12 -j RETURN
iptables -t nat -A EXIT-NODE -d 10.0.0.0/8 -j RETURN

iptables -t nat -A EXIT-NODE -p tcp -j REDIRECT --to-ports "${REDIR_PORT}"

iptables -t nat -D PREROUTING -i "${TAILSCALE_IF}" -j EXIT-NODE 2>/dev/null || true
iptables -t nat -I PREROUTING 1 -i "${TAILSCALE_IF}" -j EXIT-NODE

# --- Mangle: UDP -> TPROXY（nft；OpenWrt iptables 无 TPROXY --on-port）---
remove_nft_ts_exit_udp() {
    local h
    h=$(nft -a list chain ip mangle PREROUTING 2>/dev/null | sed -n "/iifname \"${TAILSCALE_IF}\" jump ${NFT_CHAIN}/s/.*handle \\([0-9]*\\).*/\\1/p" | head -1)
    if [ -n "${h:-}" ]; then
        nft delete rule ip mangle PREROUTING handle "$h" 2>/dev/null || true
    fi
    nft flush chain ip mangle "${NFT_CHAIN}" 2>/dev/null || true
    nft delete chain ip mangle "${NFT_CHAIN}" 2>/dev/null || true
}

remove_nft_ts_exit_udp

nft add chain ip mangle "${NFT_CHAIN}"
nft add rule ip mangle "${NFT_CHAIN}" ip daddr 127.0.0.0/8 ip protocol udp return
nft add rule ip mangle "${NFT_CHAIN}" ip daddr "${VPS_IP}" udp dport "${HY2_PORT}" return
nft add rule ip mangle "${NFT_CHAIN}" ip daddr 100.64.0.0/10 return
nft add rule ip mangle "${NFT_CHAIN}" ip daddr 192.168.0.0/16 return
nft add rule ip mangle "${NFT_CHAIN}" ip daddr 172.16.0.0/12 return
nft add rule ip mangle "${NFT_CHAIN}" ip daddr 10.0.0.0/8 return
nft add rule ip mangle "${NFT_CHAIN}" udp dport 53 return
nft add rule ip mangle "${NFT_CHAIN}" meta l4proto udp tproxy to ":${TPROXY_PORT}" meta mark set 0x00000001

nft insert rule ip mangle PREROUTING position 0 iifname "${TAILSCALE_IF}" jump "${NFT_CHAIN}"

echo "=== Done ==="
echo "NAT EXIT-NODE:"
iptables -t nat -L EXIT-NODE -n -v
echo ""
echo "nft chain ${NFT_CHAIN}:"
nft list chain ip mangle "${NFT_CHAIN}"
echo ""
echo "ip rule / table ${ROUTE_TABLE}:"
ip rule show | grep -E "fwmark|lookup ${ROUTE_TABLE}" || true
ip route show table "${ROUTE_TABLE}" || true
