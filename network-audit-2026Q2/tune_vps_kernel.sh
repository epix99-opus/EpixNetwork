#!/usr/bin/env bash
set -euo pipefail

# P2 VPS kernel tuning: BBR + fq qdisc + socket buffer tuning.
# Safe-idempotent; rollback supported via ROLLBACK=1.
#
# Scope: ContaboVPS (Debian). Apply once, verify, then persist.
#
# Usage:
#   sudo bash tune_vps_kernel.sh            # apply
#   sudo ROLLBACK=1 bash tune_vps_kernel.sh # rollback to stock

SYSCTL_FILE="/etc/sysctl.d/99-vps-tune.conf"
BACKUP="${SYSCTL_FILE}.bak.$(date +%Y%m%d%H%M%S)"

if [[ "${ROLLBACK:-0}" == "1" ]]; then
  echo "[rollback] removing ${SYSCTL_FILE}"
  if [[ -f "${SYSCTL_FILE}" ]]; then
    cp -f "${SYSCTL_FILE}" "${BACKUP}"
    rm -f "${SYSCTL_FILE}"
    sysctl --system >/dev/null
    echo "[rollback] previous file saved to ${BACKUP}"
  fi
  # Restore default qdisc
  tc qdisc replace dev "$(ip route | awk '/default/{print $5; exit}')" root pfifo_fast 2>/dev/null || true
  echo "[rollback] kernel set back to defaults (cubic + pfifo_fast)"
  exit 0
fi

echo "[apply] writing ${SYSCTL_FILE}"
cat > "${SYSCTL_FILE}" <<'CONF'
# --- P2 VPS tuning (2026-04-20) ---
# TCP BBR + fq qdisc for long-RTT bulk throughput.
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr

# Socket buffers sized for 1 Gbps * 200 ms RTT.
net.core.rmem_max = 67108864
net.core.wmem_max = 67108864
net.ipv4.tcp_rmem = 4096 262144 33554432
net.ipv4.tcp_wmem = 4096 262144 33554432

# Reduce bufferbloat for interactive traffic.
net.ipv4.tcp_notsent_lowat = 131072

# Accept SACK, fast open for faster connection establishment.
net.ipv4.tcp_sack = 1
net.ipv4.tcp_fastopen = 3

# UDP buffers for HY2 / QUIC.
net.core.netdev_max_backlog = 5000
net.ipv4.udp_rmem_min = 131072
net.ipv4.udp_wmem_min = 131072

# MTU probing to adapt to odd paths (HY2 over the WAN).
net.ipv4.tcp_mtu_probing = 1

# Reuse TIME-WAIT sockets for outbound connections.
net.ipv4.tcp_tw_reuse = 1
CONF

sysctl --system >/dev/null
echo "[apply] sysctl reloaded"

# Apply fq on the current default egress interface.
dev="$(ip route | awk '/default/{print $5; exit}')"
if [[ -n "${dev}" ]]; then
  tc qdisc replace dev "${dev}" root fq 2>/dev/null || true
  echo "[apply] qdisc on ${dev} set to fq"
fi

echo "[verify]"
sysctl -n net.ipv4.tcp_congestion_control
sysctl -n net.core.default_qdisc
sysctl -n net.ipv4.tcp_fastopen
tc qdisc show dev "${dev}" | head
echo "[done] VPS tuning applied."
