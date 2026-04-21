#!/usr/bin/env bash
set -euo pipefail

# P2 Exit Node kernel tuning: BBR + fq + MSS clamp on tailscale0 + RPS/RFS.
# Target platforms: Armbian (backup-gateway miniPC) and OpenWrt (EpixNAS RPi).
# Safe-idempotent; rollback via ROLLBACK=1.
#
# Usage:
#   sudo bash tune_exitnode_kernel.sh            # apply
#   sudo ROLLBACK=1 bash tune_exitnode_kernel.sh # rollback

TAILSCALE_IF="${TAILSCALE_IF:-tailscale0}"
MSS_CLAMP="${MSS_CLAMP:-1200}"

detect_platform() {
  if [[ -f /etc/openwrt_release ]] || grep -qiE "openwrt|istoreos" /etc/os-release 2>/dev/null; then
    echo "openwrt"; return
  fi
  echo "linux"
}

PLATFORM="$(detect_platform)"
echo "[info] platform: ${PLATFORM}"

if [[ "${ROLLBACK:-0}" == "1" ]]; then
  echo "[rollback] removing exitnode tuning"
  iptables -t mangle -D FORWARD -o "${TAILSCALE_IF}" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "${MSS_CLAMP}" 2>/dev/null || true
  iptables -t mangle -D FORWARD -i "${TAILSCALE_IF}" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "${MSS_CLAMP}" 2>/dev/null || true
  if [[ "${PLATFORM}" == "openwrt" ]]; then
    rm -f /etc/sysctl.d/99-exitnode-tune.conf
    sysctl --system >/dev/null 2>&1 || true
  else
    rm -f /etc/sysctl.d/99-exitnode-tune.conf
    sysctl --system >/dev/null 2>&1 || true
  fi
  # Restore default qdisc on default egress
  dev="$(ip route | awk '/default/{print $5; exit}')"
  [[ -n "${dev}" ]] && tc qdisc replace dev "${dev}" root pfifo_fast 2>/dev/null || true
  echo "[rollback] done"
  exit 0
fi

echo "[apply] sysctl tuning"
cat > /etc/sysctl.d/99-exitnode-tune.conf <<'CONF'
# P2 Exit Node tuning
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.core.rmem_max = 33554432
net.core.wmem_max = 33554432
net.ipv4.tcp_rmem = 4096 262144 16777216
net.ipv4.tcp_wmem = 4096 262144 16777216
net.core.netdev_max_backlog = 5000
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_tw_reuse = 1
# Enable IP forwarding for exit-node behavior.
net.ipv4.ip_forward = 1
CONF
sysctl --system >/dev/null 2>&1 || true

echo "[apply] MSS clamp on ${TAILSCALE_IF} (mss=${MSS_CLAMP})"
iptables -t mangle -C FORWARD -i "${TAILSCALE_IF}" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "${MSS_CLAMP}" 2>/dev/null \
  || iptables -t mangle -I FORWARD -i "${TAILSCALE_IF}" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "${MSS_CLAMP}"
iptables -t mangle -C FORWARD -o "${TAILSCALE_IF}" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "${MSS_CLAMP}" 2>/dev/null \
  || iptables -t mangle -I FORWARD -o "${TAILSCALE_IF}" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "${MSS_CLAMP}"

echo "[apply] fq on default egress"
dev="$(ip route | awk '/default/{print $5; exit}')"
if [[ -n "${dev}" ]]; then
  tc qdisc replace dev "${dev}" root fq 2>/dev/null || true
  echo "[apply] ${dev} -> fq"
fi

echo "[apply] RPS for multi-queue spreading"
for q in /sys/class/net/"${dev}"/queues/rx-*; do
  [[ -d "${q}" ]] || continue
  echo f > "${q}/rps_cpus" 2>/dev/null || true
done

echo "[verify]"
sysctl -n net.ipv4.tcp_congestion_control
sysctl -n net.core.default_qdisc
iptables -t mangle -S FORWARD | grep TCPMSS || echo "NO TCPMSS RULES FOUND"
tc qdisc show dev "${dev}" | head
echo "[done]"
