#!/usr/bin/env bash
set -euo pipefail

ACTION="${1:-apply}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLY_ARMBIAN="${ROOT_DIR}/scripts/apply-exit-node-iptables-armbian.sh"
ROLLBACK_ARMBIAN="${ROOT_DIR}/scripts/rollback-exit-node-iptables-armbian.sh"
APPLY_OPENWRT="${ROOT_DIR}/scripts/apply-exit-node-iptables-openwrt.sh"
ROLLBACK_OPENWRT="${ROOT_DIR}/scripts/rollback-exit-node-iptables-openwrt.sh"

detect_platform() {
  if [[ -f /etc/openwrt_release ]] || grep -qiE "openwrt|istoreos" /etc/os-release 2>/dev/null; then
    echo "openwrt"
    return
  fi

  if grep -qi "armbian" /etc/os-release 2>/dev/null; then
    echo "armbian"
    return
  fi

  echo "unknown"
}

PLATFORM="$(detect_platform)"

if [[ "${PLATFORM}" == "unknown" ]]; then
  echo "ERROR: unsupported platform; abort to avoid mis-applying rules."
  exit 2
fi

case "${ACTION}" in
  apply)
    if [[ "${PLATFORM}" == "openwrt" ]]; then
      bash "${APPLY_OPENWRT}"
    else
      bash "${APPLY_ARMBIAN}"
    fi
    ;;
  rollback)
    if [[ "${PLATFORM}" == "openwrt" ]]; then
      bash "${ROLLBACK_OPENWRT}"
    else
      bash "${ROLLBACK_ARMBIAN}"
    fi
    ;;
  *)
    echo "Usage: $0 [apply|rollback]"
    exit 1
    ;;
esac

