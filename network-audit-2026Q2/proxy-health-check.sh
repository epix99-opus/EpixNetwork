#!/bin/sh
# Health check + failover script.
# Source of truth for IPs/ports: network_facts.env (P1-H)
#
# Logic:
#   Every 60s, probe backup-gateway:$BACKUP_GW_MIHOMO_HTTP_PORT.
#   After FAIL_THRESHOLD consecutive failures, switch router DNS to local clash-meta.
#   When backup-gateway recovers, switch back to the default router DNS.

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
FACTS="${SCRIPT_DIR}/network_facts.env"

if [ ! -f "$FACTS" ]; then
    echo "ERROR: network_facts.env not found next to script: $FACTS" >&2
    exit 2
fi

# shellcheck disable=SC1090
. "$FACTS"

BACKUP_GW="${BACKUP_GW_IP}"
BACKUP_GW_PORT="${BACKUP_GW_MIHOMO_HTTP_PORT:-7890}"
CLASH_META_DNS="${EPIXNAS_CLASH_DNS_LOCAL:-127.0.0.1#1053}"
ROUTER_DNS="${ROUTER_IP}"
LOG_FILE="${LOG_FILE:-/var/log/proxy-failover.log}"
FAIL_THRESHOLD="${FAIL_THRESHOLD:-3}"
STATE_FILE="${STATE_FILE:-/tmp/proxy-health-fail-count}"

if [ -z "$BACKUP_GW" ] || [ -z "$ROUTER_DNS" ]; then
    echo "ERROR: required facts missing (BACKUP_GW_IP / ROUTER_IP)" >&2
    exit 2
fi

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOG_FILE"
}

check_backup_gw() {
    curl -s -o /dev/null -w '%{http_code}' --max-time 5 \
        "http://${BACKUP_GW}:${BACKUP_GW_PORT}/" 2>/dev/null \
        | grep -q '200\|404\|407'
    return $?
}

get_current_dns() {
    uci get dhcp.@dnsmasq[0].server 2>/dev/null | head -1
}

switch_to_local() {
    log "SWITCH: backup-gateway 不可达，切换到本地 clash-meta"
    uci del_list dhcp.@dnsmasq[0].server="$ROUTER_DNS" 2>/dev/null
    uci add_list dhcp.@dnsmasq[0].server="$CLASH_META_DNS"
    uci commit dhcp
    /etc/init.d/dnsmasq restart
    log "SWITCH: 已切换到本地 clash-meta DNS"
}

switch_to_backup() {
    log "SWITCH: backup-gateway 已恢复，切回路由器 DNS"
    uci del_list dhcp.@dnsmasq[0].server="$CLASH_META_DNS" 2>/dev/null
    uci add_list dhcp.@dnsmasq[0].server="$ROUTER_DNS"
    uci commit dhcp
    /etc/init.d/dnsmasq restart
    log "SWITCH: 已切回路由器 DNS"
}

if [ -f "$STATE_FILE" ]; then
    FAIL_COUNT=$(cat "$STATE_FILE")
else
    FAIL_COUNT=0
fi

if check_backup_gw; then
    FAIL_COUNT=0
    current_dns=$(get_current_dns)
    if [ "$current_dns" = "$CLASH_META_DNS" ]; then
        switch_to_backup
    fi
    log "OK: backup-gateway:${BACKUP_GW_PORT} 正常"
else
    FAIL_COUNT=$((FAIL_COUNT + 1))
    log "FAIL: backup-gateway:${BACKUP_GW_PORT} 不可达 (第${FAIL_COUNT}次)"
    if [ $FAIL_COUNT -ge $FAIL_THRESHOLD ]; then
        current_dns=$(get_current_dns)
        if [ "$current_dns" != "$CLASH_META_DNS" ]; then
            switch_to_local
        fi
    fi
fi

echo "$FAIL_COUNT" > "$STATE_FILE"
