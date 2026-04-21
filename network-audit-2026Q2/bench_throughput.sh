#!/usr/bin/env bash
set -euo pipefail

# P2 benchmark collector for the three slow scenarios.
# Runs standard probes and writes a JSON line per probe to:
#   network-audit-2026Q2/bench/<session_id>/<scenario>.json
#
# Scenarios:
#   pc_freesky      — PC on home LAN, via Clash/mihomo through Freesky WAN
#   pc_direct       — PC on home LAN, bypassing proxy (DIRECT baseline)
#   mobile_exit_rpi — 5G iPhone via Tailscale ExitNode EpixNAS
#   mobile_exit_mini — 5G iPhone via Tailscale ExitNode backup-gateway
#   remote_clash    — Outside home LAN, Clash subscription via HY2 preferred
#
# Probes:
#   * curl 100MB download from cachefly  (bulk TCP)
#   * curl 10MB from cloudflare speedtest (single-RTT burst)
#   * ping -c 20 cloudflare.com          (RTT/jitter)
#   * optional speedtest-cli if installed
#
# Usage:
#   bench_throughput.sh <scenario> [session_id]

SCENARIO="${1:-}"
SESSION="${2:-$(date +%Y%m%dT%H%M%SZ)}"
if [[ -z "${SCENARIO}" ]]; then
  echo "Usage: $0 <scenario> [session_id]" >&2
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${ROOT_DIR}/bench/${SESSION}"
mkdir -p "${OUT_DIR}"
OUT="${OUT_DIR}/${SCENARIO}.json"

CURL="$(command -v curl || true)"
PING="$(command -v ping || true)"
SPEEDTEST="$(command -v speedtest-cli || command -v speedtest || true)"

if [[ -z "${CURL}" ]]; then
  echo "ERROR: curl not available" >&2
  exit 2
fi

measure_download() {
  local url="$1" timeout="$2"
  "${CURL}" -sS -o /dev/null -w '%{time_total} %{speed_download} %{http_code}\n' \
    --max-time "${timeout}" "${url}" || echo "NA NA NA"
}

measure_ping() {
  local host="$1" n="$2"
  if [[ -z "${PING}" ]]; then echo "NA NA"; return; fi
  "${PING}" -c "${n}" -q "${host}" 2>/dev/null \
    | awk -F'/' '/rtt|round-trip/{print $5, $7}' || echo "NA NA"
}

echo "[bench] scenario=${SCENARIO} session=${SESSION}"

CACHEFLY_TIME_SPEED=$(measure_download "https://cachefly.cachefly.net/100mb.test" 60)
CF_TIME_SPEED=$(measure_download "https://speed.cloudflare.com/__down?bytes=10000000" 30)
CF_AI_TIME_SPEED=$(measure_download "https://chat.openai.com/cdn-cgi/trace" 15)
PING_LINE=$(measure_ping "1.1.1.1" 20)

speedtest_json=""
if [[ -n "${SPEEDTEST}" ]]; then
  speedtest_json="$(${SPEEDTEST} --json 2>/dev/null || true)"
fi

cat > "${OUT}" <<JSON
{
  "session": "${SESSION}",
  "scenario": "${SCENARIO}",
  "ts": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "host": "$(cat /proc/sys/kernel/hostname 2>/dev/null || uname -n || echo unknown)",
  "cachefly_100m": "${CACHEFLY_TIME_SPEED}",
  "cloudflare_10m": "${CF_TIME_SPEED}",
  "openai_trace": "${CF_AI_TIME_SPEED}",
  "ping_1111": "${PING_LINE}",
  "speedtest_present": $([[ -n "${SPEEDTEST}" ]] && echo true || echo false),
  "speedtest_raw": ${speedtest_json:-null}
}
JSON

echo "[bench] wrote ${OUT}"
