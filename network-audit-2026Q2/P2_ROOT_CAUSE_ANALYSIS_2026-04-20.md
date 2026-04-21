# P2 慢速三场景根因分析

**日期**: 2026-04-20  
**输入**: `NETWORK_GLOBAL_AUDIT_DIFF_REPORT_2026-04-20_v1.md`、当前 VPS `sing-box/config.json`、`clash-subscription.yaml`、`apply-exit-node-iptables*.sh`、`NETWORK_TOPOLOGY.md`  
**覆盖三场景**:
1. PC 通过 **Freesky** 访问全球
2. 手机通过 **Tailscale Exit Node** 访问全球
3. 非本地局域网（外网/5G）使用 **Clash config.yml** 访问全球

---

## 1. 三场景共享的瓶颈项（先治理，三场景都受益）

| 编号 | 证据 | 问题 | 影响 |
|---|---|---|---|
| S1 | `sing-box/config.json` 中 `hysteria2` 入站**没有** `up_mbps` / `down_mbps` / `ignore_client_bandwidth` | HY2 的 brutal 拥塞控制没有带宽提示，退化为保守模式 | 外网 + RPi/mini exit 走 HY2 吞吐被压到 30% 以下 |
| S2 | VPS `sing-box/config.json` 没有启用 TCP BBR / `fq`（需宿主 sysctl） | VLESS Reality 单流 TCP 经大 RTT 无法爬升窗口 | 长距离流到 CN 表现为起步慢、抖动大 |
| S3 | `clash-subscription.yaml` 节点 **无 `tfo`**、**无 `mptcp`**、**无 `smux`** 配置，自动选择仅基于 `url-test` 延迟 | 握手成本高、并发连接爬升慢，自动节点可能频繁抖动 | AI / GitHub / 浏览等典型多连接场景体感慢 |
| S4 | `clash-subscription.yaml` `dns` 只有 `1.1.1.1` / `8.8.8.8`，无 `fallback-filter`、无 `default-nameserver`、无 `sniffer`，且 `mode` 使用 `fake-ip` | 1) 启动期域名解析走远端 DNS，RTT 大；2) `fake-ip` 下许多客户端直接用 IP 建连，规则匹配退化为 `GEOIP` | 国内直连错误走代理，或国外应命中 AI/Telegram 的规则漏命中 |
| S5 | ExitNode 规则在 Armbian (`apply-exit-node-iptables.sh`) **没有 TCP MSS clamp**，且 `tailscale0` 默认 MTU 1280；同时未启用 BBR / fq | TCP 通过 Tailscale 隧道出包时容易 PMTU 黑洞、窗口爬不起来 | iPhone 5G + ExitNode 速度远低于 5G 直连 |
| S6 | ExitNode 使用 `REDIRECT` + `TPROXY` 捕获，但 RPi 端 `softirq` 不做 CPU 亲和、无 RPS/RFS 调整 | 小 CPU 核被 softirq 单核打满，UDP/QUIC 峰值被 CPU 处理能力限制 | iPhone 5G + RPi ExitNode 明显弱于 miniPC |
| S7 | 家网上行通过 **Freesky VPN 路由（华为）** 作为所有路由器的 WAN（含 ASUS RT-AC86U），VPS 流量被二次封装 | Freesky 本身的 MTU/加密/线路会叠加在 VLESS/HY2 之上 | PC 经 Freesky 走 VPS 时，双层加密 + 双层 MTU 损耗 |

## 2. 场景 A：PC 通过 Freesky 全球访问慢

### 现象
- PC 在家庭 LAN 内，通过 ASUS RT-AC86U → 华为 Freesky WiFi → ISP 出口。  
- 无论启用或不启用 VPS 代理，流速都被 Freesky 压住；启用 VPS 代理时进一步叠加一层加密。

### 证据链
1. 拓扑（`NETWORK_TOPOLOGY.md` §三层模型）：  
   家网 WAN 即 Freesky，不是裸 ISP。
2. 当前 `apply-exit-node-iptables.sh`、mihomo 订阅等都假定 LAN 出口干净，未针对 Freesky 封装层做 MTU/PMTU 处理。
3. Freesky 路由（华为）典型 MTU ≤ 1400，而 VLESS over TCP/TLS over Freesky 不做 MSS clamp 时，会触发 PMTU 黑洞。

### 根因（高置信度）
- **根因 A1**：双层 VPN 叠加（Freesky + VPS 代理）导致 MSS 超限 → TCP 分片 → 窗口爬不起来。  
- **根因 A2**：Freesky 走 WiFi 接入，链路本身有**带宽天花板** + **WiFi 丢包**，所有家网出境流量都共享这一个天花板。  
- **根因 A3**：ASUS 上没有**基于目的地**的策略路由，即使裸 ISP 线路存在，VPS 流量也会走 Freesky。

### 修复策略（P2 最小改动）
1. **ASUS 端**新增策略路由：**仅 VPS IP（`85.239.237.72`）走裸 ISP WAN**，其余维持原路。  
   - 产物: `network-audit-2026Q2/asus/policy_route_vps_bypass.md`
2. 家内 PC 上 Clash 打开 **TCP Fast Open / Smux**，减少握手 RTT。  
   - 订阅文件落地修改见 `configs/clash-subscription.tuned.yaml`
3. 在 Freesky 的 WAN 上做 **MSS clamp**（ASUS `iptables -t mangle -I FORWARD ... TCPMSS --clamp-mss-to-pmtu`）。  
   - 产物: `network-audit-2026Q2/asus/mss_clamp_asus.sh`

### 验证标准
- `curl -w "%{speed_download}" -o /dev/null https://cachefly.cachefly.net/100mb.test` 经 PC Clash 代理 > 当前基线 2×。  
- `tracert 85.239.237.72` 首跳不再是 Freesky 内网网关。

### 回滚
- 删除 ASUS 策略路由；摘掉 MSS clamp 规则（已在脚本中提供 rollback 分支）。

---

## 3. 场景 B：手机通过 Tailscale Exit Node 全球访问慢

### 现象
- iPhone 5G，开启 Tailscale Exit Node（EpixNAS / backup-gateway），实际下载速率远低于 5G 直连。

### 证据链
1. `apply-exit-node-iptables.sh` / `apply-exit-node-iptables-epixnas.sh`：TCP REDIRECT + UDP TPROXY 双通路完整，但未做：
   - MSS clamp（`tailscale0` MTU 1280）
   - qdisc 切到 `fq`
   - BBR 启用
   - softirq CPU 亲和
2. `sing-box` HY2 入站无带宽提示（见 S1），以 HY2 为出口时 brutal 退化。
3. 现场 `diagnostics/iphone5g_exitnode/` 指出两节点比较中 RPi 明显弱于 miniPC（对应 S6）。

### 根因（高置信度）
- **根因 B1**：TCP 经 `tailscale0 (MTU 1280)` + REDIRECT 到 mihomo → VPS VLESS 的链路路径，**没有 MSS clamp**，PMTU 不确定。  
- **根因 B2**：UDP TPROXY 转发路径上 softirq 打满 RPi 单核，峰值 CPU-bound。  
- **根因 B3**：VPS 侧 HY2 没有 `up_mbps`/`down_mbps`，即使移动端 HY2 一端正常，服务端拥塞窗口保守。  
- **根因 B4**：出口节点 (RPi/miniPC) 未启用 BBR + fq，TCP 经大 RTT 爬升慢。

### 修复策略
1. 在 `apply-exit-node-iptables*.sh` 基础上**新增 MSS clamp**（TCP 经 `tailscale0` PREROUTING / FORWARD 上都 clamp 到 1200）。  
   - 产物: `network-audit-2026Q2/tune_exitnode_kernel.sh`
2. 在 RPi / miniPC 上加载 BBR 并切 `fq` qdisc，RPS/RFS 开启。  
3. 把 HY2 入站补齐带宽提示（`up_mbps`/`down_mbps`）并开 `ignore_client_bandwidth: true`。  
   - 产物: `network-audit-2026Q2/configs/sing-box-config.tuned.json`
4. VPS 侧启用 BBR + `fq`（`tune_vps_kernel.sh`）。

### 验证标准
- iPhone 5G + ExitNode (RPi) `speedtest-cli` 下载 ≥ 5G 直连的 60%。  
- `cat /proc/sys/net/ipv4/tcp_congestion_control` 在 RPi/miniPC/VPS 均为 `bbr`。  
- `tc qdisc show dev eth0` 显示 `fq`。

### 回滚
- 每个 tune 脚本提供 `ROLLBACK=1` 分支，恢复原 qdisc 与 `cubic`。

---

## 4. 场景 C：外网使用 Clash config.yml 全球访问慢

### 现象
- 移动中使用本 VPS 派发的 `clash-subscription.yaml` 订阅，5G/酒店 WiFi 场景下代理延迟高、速率低，尤其 AI 长连接/大文件下载时明显。

### 证据链
- `clash-subscription.yaml` 关键问题：
  - `自动选择` 只基于 `url-test`，不做 `fallback`，URL 仅为 `gstatic`，不能反映真实速率。
  - 节点均缺 `tfo`、`smux`。
  - HY2 节点 `skip-cert-verify: true` + `sni: sg.glabapp.com`，依赖客户端不校验（一些客户端会因此禁用会话复用）。
  - `dns` 只使用公共 DoH/明文，缺 `fallback-filter`，国内域名部分走代理形成回程。  
  - 无 `sniffer` 与 `tun` 模式，移动客户端默认只抓 HTTP 流量，系统级 UDP/QUIC 逃逸出代理。

### 根因（高置信度）
- **根因 C1**：`自动选择` 抖动 + 无 `fallback` → 延迟抖动切换、TCP 连接复位。  
- **根因 C2**：HY2 无服务端带宽提示（S1），brutal 启动慢；客户端无带宽写法 → 结果慢。  
- **根因 C3**：DNS 策略只用国外公共 → 首包 RTT 大；国内域名也走外网解析回程成本高。  
- **根因 C4**：无 `sniffer`，`fake-ip` 情况下许多应用直接走 IP，导致 AI/Telegram 的 DOMAIN 规则漏命中 → 走兜底 `节点选择`，但规则顺序下是 `MATCH,节点选择`（选中的是 select 组，默认 VLESS Reality，长连接 TCP 慢）。

### 修复策略
1. 订阅文件修订（不动现有 canonical，直接产出并行候选 `clash-subscription.tuned.yaml`）：  
   - `自动选择` 改为 `fallback`（url-test 作为 fallback 内部成员），TTL 缩短。  
   - 所有 VLESS 节点加 `tfo: true`。  
   - HY2 节点加 `up: "200 Mbps"` / `down: "500 Mbps"`（由服务端宣告一致带宽提示）。  
   - 启用 `sniffer` 对 TLS/HTTP/QUIC 做嗅探。  
   - `dns`：  
     - 增加 `default-nameserver: [223.5.5.5, 119.29.29.29]`（启动期国内解析）  
     - `nameserver` 拆为国内/国外 `fallback-filter`，CN 域名走阿里/腾讯，海外走 DoH Cloudflare/Google。  
   - 增加 `tun` 默认关闭但预置 `auto-route: true`（供 Mac/Win 自行开启）。  
   - 规则保留，头部**新增** `DOMAIN-SUFFIX,85.239.237.72,DIRECT`（IP 字面量兜底防回环）。
2. 同步更新 VPS `sing-box/config.json`（S1/S2）：  
   - HY2 入站补齐 `up_mbps: 500` / `down_mbps: 1000` / `ignore_client_bandwidth: true`；  
   - 顶层开启 `experimental.cache_file` 给 sing-box 做规则加速。  
3. 发布流程一致性：新订阅文件通过 `verify_rule_hit_coverage.sh` + SHA-256 追加到 `SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md`。

### 验证标准
- 外网 `curl --resolve chat.openai.com:443:<fake-ip> -I https://chat.openai.com` 首包 TTFB 较旧版本 ≥ 30% 改善。  
- Speedtest（Ookla）通过 Clash 代理下载 ≥ 50 Mbps（参考值，按现场带宽调整）。  
- Clash 日志中 AI/Telegram 规则命中率为 100%（通过 `SUBSCRIPTION_HIT_TEMPLATE.md` 验收）。

### 回滚
- 保留旧版 canonical `clash-subscription.yaml` 不删除；发布清单增加新哈希条目，出现问题即回滚。

---

## 5. 交付清单（本轮 P2 产出）

- 本文档（根因）
- `network-audit-2026Q2/configs/sing-box-config.tuned.json` VPS sing-box 性能版
- `network-audit-2026Q2/configs/clash-subscription.tuned.yaml` 订阅性能版
- `network-audit-2026Q2/tune_vps_kernel.sh` VPS BBR/fq/socket 缓冲
- `network-audit-2026Q2/tune_exitnode_kernel.sh` RPi/miniPC BBR/fq/RPS/MSS clamp
- `network-audit-2026Q2/asus/policy_route_vps_bypass.md` ASUS 策略路由手册
- `network-audit-2026Q2/asus/mss_clamp_asus.sh` ASUS MSS clamp
- `network-audit-2026Q2/bench_throughput.sh` 三场景吞吐基线采集
- `network-audit-2026Q2/UNIFIED_OPS_RUNBOOK_2026-04-20.md` 30min 巡检 + 紧急恢复
- `network-audit-2026Q2/P2_EXECUTION_LOG_2026-04-20.md`
