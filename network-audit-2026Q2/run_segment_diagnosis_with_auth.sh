#!/usr/bin/env bash
set -euo pipefail

SESSION_ID="${1:-$(date +%Y%m%d_%H%M%S)}"
AUDIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${AUDIT_ROOT}/results/${SESSION_ID}/segments"
mkdir -p "${OUT_DIR}"

RPI_IP="${RPI_IP:-192.168.50.2}"
MINI_IP="${MINI_IP:-192.168.50.228}"
VPS_IP="${VPS_IP:-85.239.237.72}"

RPI_USER="${RPI_USER:-root}"
MINI_USER="${MINI_USER:-root}"
VPS_USER="${VPS_USER:-root}"

RPI_PASS="${RPI_PASS:-Z12345678}"
MINI_PASS="${MINI_PASS:-9983}"

SSH_COMMON=(-o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new)

run_on_node() {
  local outfile="$1"
  local cmd="$2"
  shift 2
  "$@" "${cmd}" > "${outfile}"
}

collect_exitnode_segment_data() {
  local node_name="$1"
  local node_user="$2"
  local node_ip="$3"
  local node_pass="$4"
  local output_file="${OUT_DIR}/${node_name}_segments.txt"

  local remote_cmd='
    set -e
    echo "=== time ==="
    date -Is
    echo "=== segment A: tailscale netcheck ==="
    tailscale netcheck 2>/dev/null || true
    echo "=== segment A: tailscale status ==="
    tailscale status 2>/dev/null || true
    echo "=== segment B: process/cpu ==="
    top -bn1 | sed -n "1,12p"
    echo "=== segment B: softirq ==="
    cat /proc/softirqs 2>/dev/null | sed -n "1,8p" || true
    echo "=== segment B: iptables nat counters ==="
    iptables -t nat -L PREROUTING -n -v 2>/dev/null | sed -n "1,40p" || true
    iptables -t nat -L MIHOMO-EXIT -n -v 2>/dev/null || true
    iptables -t nat -L EXIT-NODE -n -v 2>/dev/null || true
    echo "=== segment B: redir listener ==="
    ss -tlnp | grep -E ":7892" || netstat -tlnp 2>/dev/null | grep -E ":7892" || true
    echo "=== segment C: route to VPS ==="
    ip route get 85.239.237.72 2>/dev/null || true
    echo "=== segment C: ping VPS ==="
    ping -c 5 -W 2 85.239.237.72 2>/dev/null || true
    echo "=== segment C: ping internet ==="
    ping -c 5 -W 2 1.1.1.1 2>/dev/null || true
    echo "=== segment C: curl egress ip ==="
    curl -s --max-time 8 https://ifconfig.me || true
    echo
  '

  if command -v sshpass >/dev/null 2>&1; then
    run_on_node "${output_file}" "${remote_cmd}" \
      sshpass -p "${node_pass}" ssh "${SSH_COMMON[@]}" "${node_user}@${node_ip}"
  else
    run_on_node "${output_file}" "${remote_cmd}" \
      ssh "${SSH_COMMON[@]}" "${node_user}@${node_ip}"
  fi
}

collect_vps_segment_data() {
  local output_file="${OUT_DIR}/vps_segments.txt"
  local remote_cmd='
    set -e
    echo "=== time ==="
    date -Is
    echo "=== sing-box status ==="
    systemctl is-active sing-box || true
    echo "=== sing-box recent logs ==="
    journalctl -u sing-box -n 80 --no-pager 2>/dev/null || true
    echo "=== listening ports 2053/8443 ==="
    ss -tulnp | grep -E ":2053|:8443" || true
    echo "=== route and egress ==="
    ip route 2>/dev/null | sed -n "1,20p" || true
    curl -s --max-time 8 https://ifconfig.me || true
    echo
  '

  run_on_node "${output_file}" "${remote_cmd}" \
    ssh "${SSH_COMMON[@]}" "${VPS_USER}@${VPS_IP}"
}

collect_exitnode_segment_data "rpi_exitnode" "${RPI_USER}" "${RPI_IP}" "${RPI_PASS}"
collect_exitnode_segment_data "mini_exitnode" "${MINI_USER}" "${MINI_IP}" "${MINI_PASS}"
collect_vps_segment_data

echo "Segment diagnosis data saved to ${OUT_DIR}"

