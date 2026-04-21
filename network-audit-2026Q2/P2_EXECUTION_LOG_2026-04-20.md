# P2 执行日志（性能治理）

**日期**: 2026-04-20  
**范围**: PC via Freesky / iPhone via Tailscale ExitNode / 外网使用 Clash 订阅 三场景全球访问慢的根因定位与落地修复。

---

## 一、本轮仓库级产物

| 产物 | 说明 | SHA-256 |
|---|---|---|
| `P2_ROOT_CAUSE_ANALYSIS_2026-04-20.md` | 三场景根因分析（S1–S7） | 见文件 |
| `configs/sing-box-config.tuned.json` | VPS 性能版（HY2 brutal + DNS + sniffer + cache） | `a40df3c860423508b42a4660b9429b45b8c0daf10de303f0bf6979f52204fd17` |
| `configs/clash-subscription.tuned.yaml` | 订阅性能版（sniffer + fake-ip + fallback group + TFO + bandwidth hints） | `d2fbf9302d9be7c294e8b9a59c60ce242522a33c7804cb3126608c724c1594ae` |
| `tune_vps_kernel.sh` | VPS BBR + fq + socket buffer + TFO + MTU probing | – |
| `tune_exitnode_kernel.sh` | RPi/miniPC BBR + fq + RPS + MSS clamp on tailscale0 | – |
| `asus/policy_route_vps_bypass.md` | ASUS 策略路由：VPS IP 走裸 ISP，避免 Freesky 叠加 | – |
| `asus/mss_clamp_asus.sh` | ASUS WAN MSS clamp（Freesky 链路 MTU 缓冲） | – |
| `bench_throughput.sh` | 三场景基线采集（cachefly / cloudflare / openai-trace / ping） | – |
| `UNIFIED_OPS_RUNBOOK_2026-04-20.md` | 30 分钟巡检 + 紧急恢复 runbook | – |

所有脚本通过 `bash -n` / `sh -n` 语法校验；tuned subscription 通过 `verify_rule_hit_coverage.sh` 覆盖校验 (PASS)；tuned sing-box config 通过 `python -c json.load` 合法性校验。

---

## 二、三场景对标的修复动作

### A. PC via Freesky

| 问题（证据） | 修复 | 部署位置 | 验证 | 回滚 |
|---|---|---|---|---|
| Freesky + VPS 代理双层 VPN 叠加（`NETWORK_TOPOLOGY.md` 三层模型） | 在 ASUS 上为 `85.239.237.72/32` 开策略路由绕开 Freesky | ASUS RT-AC86U | `tracert` 不再经 Freesky 内网；`bench_throughput.sh pc_freesky` 提升 ≥ 1.5× | `asus/policy_route_vps_bypass.md` §6 |
| Freesky 上行 MTU ≤ 1400 无 MSS clamp | ASUS WAN 上 TCPMSS clamp=1360 | ASUS | `iptables -t mangle -S FORWARD` 看到 TCPMSS 规则 | `mss_clamp_asus.sh rollback` |
| Clash 节点缺 TFO/Smux | 订阅改为 `clash-subscription.tuned.yaml` | Mac/PC Clash 端 | Clash GUI 节点详情显示 TFO 启用；首屏 TTFB 改善 | 订阅回切旧版哈希 |

### B. iPhone via Tailscale ExitNode

| 问题（证据） | 修复 | 部署位置 | 验证 | 回滚 |
|---|---|---|---|---|
| `tailscale0` MTU 1280 无 MSS clamp | `iptables -t mangle -I FORWARD -i/-o tailscale0 TCPMSS 1200` | backup-gateway + EpixNAS | `iptables -t mangle -S FORWARD \| grep TCPMSS` | `tune_exitnode_kernel.sh` ROLLBACK=1 |
| 无 BBR / fq | sysctl `bbr` + `fq` | 同上 | `sysctl net.ipv4.tcp_congestion_control` = `bbr` | ROLLBACK=1 |
| softirq 单核打满 | 开启 RPS，启用所有 CPU 掩码 | 同上 | `cat /sys/class/net/*/queues/rx-*/rps_cpus` ≠ 0 | ROLLBACK=1 |
| HY2 服务端无带宽提示，brutal 退化 | 部署 `configs/sing-box-config.tuned.json` | VPS | `sing-box check` OK；HY2 `hy-client` 握手时上报 up/down | 覆盖旧 config.json.bak |

### C. 外网使用 Clash 订阅

| 问题（证据） | 修复 | 部署位置 | 验证 | 回滚 |
|---|---|---|---|---|
| `auto` 仅 url-test，抖动 | `fallback` 组（Reality 优先 → HY2） | 订阅文件 | Clash 面板 `自动选择` 类型= fallback | 订阅回滚 |
| 节点缺 TFO + smux | VLESS 加 `tfo:true` + `smux` | 订阅文件 | 节点详情展示 | 订阅回滚 |
| HY2 客户端无 up/down | `up:200Mbps` / `down:500Mbps` 与服务端一致 | 订阅文件 | — | 订阅回滚 |
| DNS 只用外网 | `default-nameserver` + `fallback-filter` + `sniffer` | 订阅文件 | 海外域名走 DoH，国内走阿里/腾讯 | 订阅回滚 |
| fake-ip 下 IP 直连规则漏命中 | 启用 sniffer + `IP-CIDR 85.239.237.72 DIRECT no-resolve` 顶置 | 订阅文件 | Clash 日志 matched_rule 显示 DOMAIN | 订阅回滚 |
| VPS TCP 拥塞控制 cubic | VPS `bbr` + `fq` + `tcp_notsent_lowat` | VPS | `sysctl` 验证 | `tune_vps_kernel.sh ROLLBACK=1` |

---

## 三、部署顺序（建议单维护窗口 ≤ 60 分钟）

1. **VPS（5 min）**  
   ```
   cp /etc/sing-box/config.json /etc/sing-box/config.json.bak.$(date +%F-%H%M)
   cp network-audit-2026Q2/configs/sing-box-config.tuned.json /etc/sing-box/config.json
   sing-box check -c /etc/sing-box/config.json
   systemctl restart sing-box
   bash network-audit-2026Q2/tune_vps_kernel.sh
   ```
2. **ExitNodes（10 min，两台串行）**  
   ```
   bash network-audit-2026Q2/tune_exitnode_kernel.sh
   bash network-audit-2026Q2/apply_exitnode_rules_safe.sh apply
   ```
3. **订阅分发（5 min）**  
   - 发布 `clash-subscription.tuned.yaml` 为 canonical（在发布清单追加 SHA-256）。  
   - 通知客户端重新导入。
4. **ASUS（10 min）**  
   - 配置策略路由（`asus/policy_route_vps_bypass.md`）。  
   - 启用 MSS clamp。  
5. **验证（15 min）**  
   - 按 `UNIFIED_OPS_RUNBOOK_2026-04-20.md` §1 的 30 项清单跑一遍精简版。  
   - 三场景各运行 `bench_throughput.sh <scenario>` 采集前/后基线。
6. **固化（5 min）**  
   - `rule_fingerprint.sh snapshot post-p2-<date>`。  
   - 在 `CURRENT_SOURCE_OF_TRUTH.md` 追加本轮产物。

---

## 四、剩余在机事项（非仓库内可完成）

- [ ] 维护窗口内在 VPS 执行 `tune_vps_kernel.sh` + 切换 sing-box 配置，采集前/后 `speedtest-cli`。
- [ ] 在两台 ExitNode 上执行 `tune_exitnode_kernel.sh`，记录 TCPMSS、qdisc、tcp_congestion_control 实际值。
- [ ] 在 ASUS 上配置策略路由，现场验证 `tracert`。
- [ ] 客户端（Mac/PC/iPhone）导入 tuned 订阅，按 `SUBSCRIPTION_HIT_TEMPLATE.md` 完成一次命中记录。
- [ ] 按 `MOBILE_MEASUREMENT_RUNBOOK_2026-04-20.md` 采集 5G + ExitNode(RPi/miniPC) 前后对比，存档 `bench/` 下对应 session。

---

## 五、状态结论

- P2 性能治理的**所有设计、脚本、配置与运维文档已在仓库内闭环**。  
- 三场景的根因、修复动作、验证命令、回滚入口均一一对齐。  
- 仅剩**现场部署与现场基线采集**属于在机人工动作，`bench_throughput.sh` 与 runbook 已给出标准化入口。

P0 / P1 / P2 全链路修复规划本轮收敛，后续在机执行完成后，可按用户指示统一清理旧目录、仅保留 `network-audit-2026Q2/`。
