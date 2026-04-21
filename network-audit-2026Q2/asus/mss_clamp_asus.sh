#!/bin/sh
# ASUS RT-AC86U MSS clamp on WAN to dodge PMTU black-holes introduced by
# Freesky overlay. Apply from jffs/scripts/firewall-start or /jffs/scripts/wan-start.
#
# Usage:
#   sh mss_clamp_asus.sh [apply|rollback]

ACTION="${1:-apply}"
WAN_IF="${WAN_IF:-eth0}"   # adjust to actual WAN interface (Freesky side)
MSS="${MSS:-1360}"          # Freesky MTU typically <=1400, leave 40B TCP/IP overhead

if [ "$ACTION" = "rollback" ]; then
  iptables -t mangle -D FORWARD -o "$WAN_IF" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS" 2>/dev/null || true
  iptables -t mangle -D FORWARD -i "$WAN_IF" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS" 2>/dev/null || true
  echo "rolled back"
  exit 0
fi

iptables -t mangle -C FORWARD -o "$WAN_IF" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS" 2>/dev/null \
  || iptables -t mangle -I FORWARD -o "$WAN_IF" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS"
iptables -t mangle -C FORWARD -i "$WAN_IF" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS" 2>/dev/null \
  || iptables -t mangle -I FORWARD -i "$WAN_IF" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss "$MSS"

echo "MSS clamp applied on $WAN_IF (mss=$MSS)"
