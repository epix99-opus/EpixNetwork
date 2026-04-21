#!/usr/bin/env bash
set -euo pipefail

# Rule fingerprint snapshot + diff for P1-D (rule drift detection).
# Usage:
#   rule_fingerprint.sh snapshot [label]
#   rule_fingerprint.sh diff <label-a> <label-b>
#   rule_fingerprint.sh latest-diff                # diff last 2 snapshots
#
# Snapshots are stored under: network-audit-2026Q2/fingerprints/<host>/<timestamp>[_label]/
# Each snapshot contains:
#   - iptables-save.txt (if iptables-save exists)
#   - nft-ruleset.txt (if nft exists)
#   - ip-rule.txt / ip-route-tables.txt
#   - fingerprint.sha256 (hash of canonical inputs)

ACTION="${1:-snapshot}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOST="$(cat /proc/sys/kernel/hostname 2>/dev/null || uname -n || echo unknown)"
BASE_DIR="${ROOT_DIR}/fingerprints/${HOST}"
mkdir -p "${BASE_DIR}"

snapshot() {
  local label="${1:-}"
  local ts
  ts="$(date -u +%Y%m%dT%H%M%SZ)"
  local suffix=""
  [[ -n "${label}" ]] && suffix="_${label}"
  local dir="${BASE_DIR}/${ts}${suffix}"
  mkdir -p "${dir}"

  if command -v iptables-save >/dev/null 2>&1; then
    iptables-save > "${dir}/iptables-save.txt" 2>/dev/null || true
  fi
  if command -v nft >/dev/null 2>&1; then
    nft list ruleset > "${dir}/nft-ruleset.txt" 2>/dev/null || true
  fi
  if command -v ip >/dev/null 2>&1; then
    ip rule show > "${dir}/ip-rule.txt" 2>/dev/null || true
    : > "${dir}/ip-route-tables.txt"
    for t in main 100 200; do
      echo "### table ${t}" >> "${dir}/ip-route-tables.txt"
      ip route show table "${t}" 2>/dev/null >> "${dir}/ip-route-tables.txt" || true
    done
  fi

  # Canonical hash: concatenate inputs in a fixed order and hash.
  {
    cat "${dir}/iptables-save.txt" 2>/dev/null || true
    cat "${dir}/nft-ruleset.txt"   2>/dev/null || true
    cat "${dir}/ip-rule.txt"       2>/dev/null || true
    cat "${dir}/ip-route-tables.txt" 2>/dev/null || true
  } | ( command -v sha256sum >/dev/null 2>&1 && sha256sum || shasum -a 256 ) \
    | awk '{print $1}' > "${dir}/fingerprint.sha256"

  echo "Snapshot written: ${dir}"
  echo "Fingerprint: $(cat "${dir}/fingerprint.sha256")"
}

diff_snapshots() {
  local a="$1"
  local b="$2"

  if [[ ! -d "${a}" || ! -d "${b}" ]]; then
    echo "ERROR: snapshot dir not found: ${a} | ${b}" >&2
    exit 2
  fi

  local fa fb
  fa="$(cat "${a}/fingerprint.sha256" 2>/dev/null || echo "missing")"
  fb="$(cat "${b}/fingerprint.sha256" 2>/dev/null || echo "missing")"

  echo "A: ${a} => ${fa}"
  echo "B: ${b} => ${fb}"

  if [[ "${fa}" == "${fb}" ]]; then
    echo "PASS: fingerprints identical, no rule drift."
    return 0
  fi

  echo "DRIFT: fingerprints differ. Showing diffs:"
  for f in iptables-save.txt nft-ruleset.txt ip-rule.txt ip-route-tables.txt; do
    if [[ -f "${a}/${f}" && -f "${b}/${f}" ]]; then
      echo "----- diff: ${f} -----"
      diff -u "${a}/${f}" "${b}/${f}" || true
    fi
  done
  return 3
}

resolve_label() {
  local label="$1"
  local found
  found="$(ls -dt "${BASE_DIR}"/*"${label}"* 2>/dev/null | head -n1 || true)"
  if [[ -z "${found}" ]]; then
    echo "ERROR: no snapshot matching label '${label}' under ${BASE_DIR}" >&2
    exit 2
  fi
  echo "${found}"
}

case "${ACTION}" in
  snapshot)
    snapshot "${2:-}"
    ;;
  diff)
    [[ $# -ge 3 ]] || { echo "Usage: $0 diff <label-a> <label-b>" >&2; exit 1; }
    a_dir="$(resolve_label "$2")"
    b_dir="$(resolve_label "$3")"
    diff_snapshots "${a_dir}" "${b_dir}"
    ;;
  latest-diff)
    mapfile -t recent < <(ls -dt "${BASE_DIR}"/*/ 2>/dev/null | head -n2)
    if [[ ${#recent[@]} -lt 2 ]]; then
      echo "ERROR: need at least 2 snapshots under ${BASE_DIR}" >&2
      exit 2
    fi
    diff_snapshots "${recent[1]%/}" "${recent[0]%/}"
    ;;
  *)
    echo "Usage: $0 [snapshot [label] | diff <a> <b> | latest-diff]"
    exit 1
    ;;
esac
