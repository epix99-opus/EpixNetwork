#!/usr/bin/env bash
set -euo pipefail

# Drive rule_fingerprint.sh on remote nodes (backup-gateway / EpixNAS).
# Requires sshpass and SSH reachability. Snapshots are pulled back
# to the local fingerprints/ tree so drift is auditable in the repo.
#
# Usage:
#   remote_rule_fingerprint.sh snapshot <label>
#   remote_rule_fingerprint.sh latest-diff
#
# Env overrides:
#   BACKUP_GW_HOST / BACKUP_GW_USER / BACKUP_GW_PASS
#   EPIXNAS_HOST   / EPIXNAS_USER   / EPIXNAS_PASS

ACTION="${1:-snapshot}"
LABEL="${2:-ad-hoc}"

BACKUP_GW_HOST="${BACKUP_GW_HOST:-192.168.50.228}"
BACKUP_GW_USER="${BACKUP_GW_USER:-epix}"
BACKUP_GW_PASS="${BACKUP_GW_PASS:-}"

EPIXNAS_HOST="${EPIXNAS_HOST:-192.168.50.2}"
EPIXNAS_USER="${EPIXNAS_USER:-root}"
EPIXNAS_PASS="${EPIXNAS_PASS:-}"

LOCAL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FP_DIR="${LOCAL_DIR}/fingerprints"
mkdir -p "${FP_DIR}"

if ! command -v sshpass >/dev/null 2>&1; then
  echo "ERROR: sshpass is required for this helper." >&2
  exit 2
fi

remote_snapshot() {
  local host="$1" user="$2" pass="$3" label="$4" tag="$5"

  [[ -n "${pass}" ]] || { echo "WARN: password for ${tag} not provided, skipping."; return 0; }

  echo "== Snapshot ${tag} (${user}@${host}) =="

  local remote_cmd='
HOST=$(cat /proc/sys/kernel/hostname 2>/dev/null || uname -n || echo unknown)
TS=$(date -u +%Y%m%dT%H%M%SZ)
DIR="/tmp/rule-fp-${TS}-__LABEL__"
mkdir -p "${DIR}"
command -v iptables-save >/dev/null 2>&1 && iptables-save > "${DIR}/iptables-save.txt" 2>/dev/null || true
command -v nft >/dev/null 2>&1 && nft list ruleset > "${DIR}/nft-ruleset.txt" 2>/dev/null || true
command -v ip >/dev/null 2>&1 && ip rule show > "${DIR}/ip-rule.txt" 2>/dev/null || true
: > "${DIR}/ip-route-tables.txt"
for t in main 100 200; do
  echo "### table ${t}" >> "${DIR}/ip-route-tables.txt"
  ip route show table "${t}" 2>/dev/null >> "${DIR}/ip-route-tables.txt" || true
done
{
  cat "${DIR}/iptables-save.txt" 2>/dev/null || true
  cat "${DIR}/nft-ruleset.txt"   2>/dev/null || true
  cat "${DIR}/ip-rule.txt"       2>/dev/null || true
  cat "${DIR}/ip-route-tables.txt" 2>/dev/null || true
} | ( command -v sha256sum >/dev/null 2>&1 && sha256sum || shasum -a 256 ) \
  | awk "{print \$1}" > "${DIR}/fingerprint.sha256"
tar -C /tmp -czf "/tmp/rule-fp-${TS}-__LABEL__.tgz" "$(basename "${DIR}")"
echo "REMOTE_ARCHIVE=/tmp/rule-fp-${TS}-__LABEL__.tgz"
echo "REMOTE_DIR=${DIR}"
cat "${DIR}/fingerprint.sha256"
'
  remote_cmd="${remote_cmd//__LABEL__/${label}}"

  local out
  out="$(sshpass -p "${pass}" ssh -o StrictHostKeyChecking=no "${user}@${host}" "${remote_cmd}")"
  echo "${out}"

  local archive
  archive="$(echo "${out}" | awk -F= '/^REMOTE_ARCHIVE=/{print $2}')"
  if [[ -z "${archive}" ]]; then
    echo "WARN: no archive produced on ${tag}" >&2
    return 0
  fi

  local target="${FP_DIR}/${tag}"
  mkdir -p "${target}"
  sshpass -p "${pass}" scp -o StrictHostKeyChecking=no "${user}@${host}:${archive}" "${target}/"
  tar -xzf "${target}/$(basename "${archive}")" -C "${target}"
  rm -f "${target}/$(basename "${archive}")"
  sshpass -p "${pass}" ssh -o StrictHostKeyChecking=no "${user}@${host}" "rm -f '${archive}' && rm -rf '$(echo "${out}" | awk -F= '/^REMOTE_DIR=/{print $2}')'" || true
  echo "Pulled: ${target}"
}

latest_diff() {
  local tag="$1"
  local target="${FP_DIR}/${tag}"
  mapfile -t recent < <(ls -dt "${target}"/rule-fp-*-*/ 2>/dev/null | head -n2)
  if [[ ${#recent[@]} -lt 2 ]]; then
    echo "SKIP ${tag}: need >=2 snapshots under ${target}"
    return 0
  fi
  echo "== Diff ${tag} =="
  bash "$(dirname "${BASH_SOURCE[0]}")/rule_fingerprint.sh" diff "$(basename "${recent[1]%/}")" "$(basename "${recent[0]%/}")" || true
}

case "${ACTION}" in
  snapshot)
    remote_snapshot "${BACKUP_GW_HOST}" "${BACKUP_GW_USER}" "${BACKUP_GW_PASS}" "${LABEL}" "backup-gateway"
    remote_snapshot "${EPIXNAS_HOST}"   "${EPIXNAS_USER}"   "${EPIXNAS_PASS}"   "${LABEL}" "epixnas"
    ;;
  latest-diff)
    latest_diff "backup-gateway"
    latest_diff "epixnas"
    ;;
  *)
    echo "Usage: $0 [snapshot <label> | latest-diff]"
    exit 1
    ;;
esac
