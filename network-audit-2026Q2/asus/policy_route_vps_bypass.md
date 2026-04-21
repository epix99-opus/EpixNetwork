# ASUS RT-AC86U 策略路由：VPS 流量绕开 Freesky

**日期**: 2026-04-20  
**目标**: PC / 家内设备访问 `85.239.237.72:2053`/`8443` 时**不走** Freesky WiFi 上行，走裸 ISP 光猫 WAN，消除双层 VPN 叠加。

> 前提：ASUS RT-AC86U 已启用 Merlin 固件（或原版固件的 "OpenVPN Client / Policy Route" 面板，只要支持策略路由即可）。如果未装 Merlin，可用 Asuswrt-Merlin 社区固件；若不方便改固件，见 §4 的 iptables-only 替代方案。

---

## 1. 现状

```
PC  ->  ASUS RT-AC86U (192.168.50.1)
             |
             +-- WAN (Freesky WiFi, 华为路由器)
                    |
                    +-- ISP (天津联通)
                           |
                           +-- Internet (VPS 85.239.237.72)
```

所有出境流量都经过 Freesky，造成：
- Freesky 自身的 VPN 加解密开销叠加在 VLESS/HY2 之上；
- Freesky WiFi 带宽天花板（≤ 200 Mbps）压制。

## 2. 目标状态

```
PC  -> ASUS
          |-- WAN1 = Freesky WiFi (一般流量)
          |-- WAN2 = 裸 ISP (仅 VPS IP 直连)
```

## 3. Merlin 方案（推荐）

1. **启用 Dual WAN**（WebUI → WAN → Dual WAN）
   - Primary WAN = Freesky WiFi（保持现状）
   - Secondary WAN = 裸 ISP 光猫（通过 LAN 桥接或 WAN2 口）
   - 切换模式 = **Load Balance + Routing Rules**（非故障转移）
2. **添加策略路由**（WebUI → WAN → Dual WAN → Routing Rules）

   | Source IP | Destination IP | Interface | 备注 |
   |---|---|---|---|
   | 0.0.0.0 / 0 | 85.239.237.72 / 32 | WAN2 (裸 ISP) | VPS VLESS/HY2 走直连 |
   | 0.0.0.0 / 0 | 0.0.0.0 / 0         | WAN1 (Freesky) | 默认走 Freesky |

3. **保存并重启 WAN 服务**。

## 4. iptables-only 替代方案（无 Merlin）

如果路由器只支持单 WAN，并且没有另外的出口口，就在 ASUS 上做 **fwmark + 策略路由** 走裸 ISP 网关：

```
# ssh 登录 ASUS
# 变量
BARE_ISP_GW="192.168.99.1"     # 直接连接 ISP 光猫的下一跳网关
BARE_ISP_IF="eth0"              # ASUS 上连接光猫的实际物理接口
VPS_IP="85.239.237.72"

# 路由表 201 指向裸 ISP
ip route add table 201 default via "$BARE_ISP_GW" dev "$BARE_ISP_IF"
ip rule add to "$VPS_IP" lookup 201

# 持久化（ASUS 可以放到 services-start）
```

> 如果 ASUS 本身只有一个 WAN 口，则需要先把光猫改成桥接 + ASUS PPPoE，并让 Freesky 通过独立 VLAN/子网提供 WAN 接入；这属于较重的结构改造，先不在本轮强制执行。

## 5. 验证

```
# PC 上
tracert 85.239.237.72
# 期望：首跳为 ASUS 内网网关（192.168.50.1），下一跳就是 ISP 公网网关，不出现 Freesky (华为) 内网段。

curl -w "\nspeed=%{speed_download}\n" -o /dev/null \
     --resolve test.com:443:85.239.237.72 \
     https://85.239.237.72:2053/  # 只是证明链路可达，不必 200
```

同时在 Clash 日志里观察 US-Seattle-Reality 延迟，应比绕 Freesky 时下降 20%+。

## 6. 回滚

- Merlin 方案：在 Routing Rules 里删除 VPS 条目；  
- iptables-only 方案：
  ```
  ip rule del to "$VPS_IP" lookup 201
  ip route flush table 201
  ```
