#!/usr/bin/env bash
set -euo pipefail

SESSION_ID="${1:-$(date +%Y%m%d_%H%M%S)}"
AUDIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${AUDIT_ROOT}/results/${SESSION_ID}"
mkdir -p "${OUT_DIR}/raw" "${OUT_DIR}/iphone"

RPI_IP="${RPI_IP:-192.168.50.2}"
MINI_IP="${MINI_IP:-192.168.50.228}"
VPS_IP="${VPS_IP:-85.239.237.72}"

RPI_USER="${RPI_USER:-root}"
MINI_USER="${MINI_USER:-root}"
VPS_USER="${VPS_USER:-root}"

RPI_PASS="${RPI_PASS:-Z12345678}"
MINI_PASS="${MINI_PASS:-9983}"

SSH_COMMON=(-o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new)

collect_node() {
  local node_name="$1"
  local node_cmd="$2"
  local output_file="${OUT_DIR}/raw/${node_name}_baseline.txt"
  eval "${node_cmd}" > "${output_file}"
}

REMOTE_BASELINE_CMD='
set -e
echo "=== node ==="
cat /proc/sys/kernel/hostname 2>/dev/null || uname -n || echo unknown
echo "=== time ==="
date -Is
echo "=== uptime ==="
uptime
echo "=== cpu (top) ==="
top -bn1 | sed -n "1,8p"
echo "=== memory ==="
free -h || true
echo "=== network addr ==="
ip -br a || ifconfig || true
echo "=== tailscale status ==="
tailscale status 2>/dev/null || true
echo "=== tailscale netcheck ==="
tailscale netcheck 2>/dev/null || true
echo "=== egress ip direct ==="
curl -s --max-time 8 https://ifconfig.me || true
echo
'

collect_node "vps" "ssh ${SSH_COMMON[*]} ${VPS_USER}@${VPS_IP} '$REMOTE_BASELINE_CMD'"

if command -v sshpass >/dev/null 2>&1; then
  collect_node "rpi_exitnode" "sshpass -p '${RPI_PASS}' ssh ${SSH_COMMON[*]} ${RPI_USER}@${RPI_IP} '$REMOTE_BASELINE_CMD'"
  collect_node "mini_exitnode" "sshpass -p '${MINI_PASS}' ssh ${SSH_COMMON[*]} ${MINI_USER}@${MINI_IP} '$REMOTE_BASELINE_CMD'"
else
  collect_node "rpi_exitnode" "ssh ${SSH_COMMON[*]} ${RPI_USER}@${RPI_IP} '$REMOTE_BASELINE_CMD'"
  collect_node "mini_exitnode" "ssh ${SSH_COMMON[*]} ${MINI_USER}@${MINI_IP} '$REMOTE_BASELINE_CMD'"
fi

cat > "${OUT_DIR}/iphone/iphone_speedtest_template.csv" <<'EOF'
scenario,run,download_mbps,upload_mbps,ping_ms,jitter_ms,notes
5g_direct,1,,,,,
5g_direct,2,,,,,
5g_direct,3,,,,,
5g_tailscale_no_exit,1,,,,,
5g_tailscale_no_exit,2,,,,,
5g_tailscale_no_exit,3,,,,,
5g_exit_rpi,1,,,,,
5g_exit_rpi,2,,,,,
5g_exit_rpi,3,,,,,
5g_exit_minipc,1,,,,,
5g_exit_minipc,2,,,,,
5g_exit_minipc,3,,,,,
EOF

echo "Baseline collection scaffold done: ${OUT_DIR}"

