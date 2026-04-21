#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <session_id>"
  echo "Example: $0 manual_20260421_120408"
  exit 1
fi

SESSION_ID="$1"
AUDIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="${AUDIT_ROOT}/results/${SESSION_ID}"

required_files=(
  "${BASE_DIR}/raw/vps_baseline.txt"
  "${BASE_DIR}/raw/rpi_exitnode_baseline.txt"
  "${BASE_DIR}/raw/mini_exitnode_baseline.txt"
  "${BASE_DIR}/segments/vps_segments.txt"
  "${BASE_DIR}/segments/rpi_exitnode_segments.txt"
  "${BASE_DIR}/segments/mini_exitnode_segments.txt"
  "${BASE_DIR}/iphone/iphone_speedtest_template.csv"
)

missing=0
echo "Checking mobile evidence for session: ${SESSION_ID}"
for f in "${required_files[@]}"; do
  if [[ -f "${f}" ]]; then
    echo "[OK] ${f}"
  else
    echo "[MISSING] ${f}"
    missing=$((missing + 1))
  fi
done

if [[ ${missing} -eq 0 ]]; then
  echo "PASS: mobile evidence is complete."
  exit 0
fi

echo "FAIL: ${missing} required files missing."
exit 2

