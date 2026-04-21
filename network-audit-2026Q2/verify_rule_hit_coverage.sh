#!/usr/bin/env bash
set -euo pipefail

# Static verification of key rule coverage inside a subscription file.
# This does NOT replace live client hit verification, but it gates the
# canonical file against a minimum rule inventory before publish.

TARGET="${1:-contaboVPS/vpn-service/client-subscription/clash-subscription.yaml}"

if [[ ! -f "${TARGET}" ]]; then
  echo "[FAIL] target not found: ${TARGET}"
  exit 2
fi

required_patterns=(
  "DOMAIN-SUFFIX,openai.com"
  "DOMAIN-SUFFIX,anthropic.com"
  "DOMAIN,api.telegram.org"
  "DOMAIN-SUFFIX,t.me"
  "DOMAIN-SUFFIX,github.com"
  "GEOIP,CN"
  "MATCH,"
)

missing=0
echo "Verifying rule coverage in: ${TARGET}"
for pattern in "${required_patterns[@]}"; do
  if grep -F -q "${pattern}" "${TARGET}"; then
    echo "[OK] ${pattern}"
  else
    echo "[MISSING] ${pattern}"
    missing=$((missing + 1))
  fi
done

if [[ ${missing} -eq 0 ]]; then
  echo "PASS: canonical subscription file contains minimum rule coverage."
  exit 0
fi

echo "FAIL: ${missing} required patterns missing."
exit 3
