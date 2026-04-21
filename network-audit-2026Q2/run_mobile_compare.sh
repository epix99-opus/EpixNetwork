#!/usr/bin/env bash
set -euo pipefail

# Thin wrapper that runs diagnostics/iphone5g_exitnode/compare_exitnodes.py
# against a given session's iphone speedtest CSV and archives the JSON
# into network-audit-2026Q2/mobile-compare/<session>/compare_result.json.
#
# Usage:
#   run_mobile_compare.sh <session_id>
#     e.g. run_mobile_compare.sh manual_20260421_120408

SESSION="${1:-}"
if [[ -z "${SESSION}" ]]; then
  echo "Usage: $0 <session_id>" >&2
  exit 1
fi

AUDIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CSV="${AUDIT_ROOT}/results/${SESSION}/iphone/iphone_speedtest_template.csv"
OUT_DIR="${AUDIT_ROOT}/mobile-compare/${SESSION}"
OUT_JSON="${OUT_DIR}/compare_result.json"
OUT_LOG="${OUT_DIR}/compare_run.log"

if [[ ! -f "${CSV}" ]]; then
  echo "ERROR: CSV not found: ${CSV}" >&2
  exit 2
fi

mkdir -p "${OUT_DIR}"

if ! python3 "${AUDIT_ROOT}/tools/compare_exitnodes.py" "${CSV}" \
     > "${OUT_JSON}" 2> "${OUT_LOG}"; then
  echo "compare_exitnodes.py failed, see ${OUT_LOG}" >&2
  exit 3
fi

hint=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("bottleneck_hint",{}).get("value","unknown"))' "${OUT_JSON}")
echo "Session: ${SESSION}"
echo "Result : ${OUT_JSON}"
echo "Hint   : ${hint}"

case "${hint}" in
  insufficient_data)
    echo "STATUS: NEED_MORE_DATA — fill iPhone CSV and re-run."
    exit 10
    ;;
  *)
    echo "STATUS: OK"
    ;;
esac
