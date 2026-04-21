# 家庭网络 + 代理/VPN 统一运维 Runbook

**日期**: 2026-04-20  
**适用范围**: ContaboVPS (sing-box) + backup-gateway (Armbian + mihomo) + EpixNAS (OpenWrt + clash-meta) + ASUS 家庭路由 + Freesky WAN  
**前置依赖**: `P0_COMPLETION_REPORT_2026-04-20.md`、`P1_EXECUTION_LOG_2026-04-20.md`、`P2_ROOT_CAUSE_ANALYSIS_2026-04-20.md`

---

## 1. 30 分钟巡检清单（每日或每次维护后）

| # | 检查项 | 命令/入口 | 通过标准 |
|---|---|---|---|
| 1 | VPS sing-box 存活 | VPS: `systemctl is-active sing-box` | `active` |
| 2 | VPS 出口 IP | VPS: `curl -s ifconfig.me` | 85.239.237.72 |
| 3 | VPS BBR + fq | VPS: `sysctl -n net.ipv4.tcp_congestion_control net.core.default_qdisc` | `bbr` / `fq` |
| 4 | VPS HY2 监听 | VPS: `ss -ulpn \| grep :8443` | 有监听 |
| 5 | VPS VLESS 监听 | VPS: `ss -tlpn \| grep :2053` | 有监听 |
| 6 | backup-gateway mihomo | `ssh backup-gw systemctl is-active mihomo` | `active` |
| 7 | EpixNAS clash-meta | `ssh EpixNAS /etc/init.d/mihomo status` | `running` |
| 8 | ExitNode 规则落地 | `ssh 节点 iptables -S MIHOMO-EXIT \| head` | 规则完整 |
| 9 | 规则漂移 | 本地: `network-audit-2026Q2/remote_rule_fingerprint.sh latest-diff` | PASS（无 drift）或已审阅的改动 |
| 10 | 健康检查脚本 | `ssh 节点 tail -n 20 /var/log/proxy-failover.log` | 无连续 FAIL |
| 11 | 订阅校验 | 本地: `verify_rule_hit_coverage.sh` | PASS |
| 12 | Tailscale 联通 | `tailscale status \| head` | 两个 ExitNode 均 online |
| 13 | Tailscale netcheck | `tailscale netcheck` | DERP 延迟 < 200 ms |
| 14 | Mac Clash 命中 AI | Clash 日志过滤 `openai.com` | 命中 `AI` |
| 15 | iPhone 5G 实测 | 按 `MOBILE_MEASUREMENT_RUNBOOK_2026-04-20.md` 跑 1 轮 | `bottleneck_hint` 稳定或优于基线 |
| 16 | Freesky 直连旁路 | PC: `tracert 85.239.237.72` | 不出现华为内网段 |

巡检整体执行时长控制在 **30 分钟内**。发现 ❌ 项按 §3 紧急恢复流程处理。

---

## 2. 三场景快速验证流程

### 2.1 场景 A：PC 通过 Freesky

1. PC 连接 ASUS Wi-Fi。  
2. `tracert 85.239.237.72` — 期望不经过 Freesky 内网。  
3. 通过 Clash 代理下载 100 MB（`bench_throughput.sh pc_freesky`）。  
4. 基线对比：启用策略路由后 `speed_download` ≥ 未启用 1.5×。

### 2.2 场景 B：iPhone 通过 Tailscale ExitNode

1. 5G 开网，Tailscale 打开 ExitNode = EpixNAS → 按 `MOBILE_MEASUREMENT_RUNBOOK_2026-04-20.md` 跑 3 次。  
2. 切换到 ExitNode = backup-gateway 再跑 3 次。  
3. `run_mobile_compare.sh <session>` 输出 `bottleneck_hint` 稳定。

### 2.3 场景 C：外网使用 Clash 订阅

1. iPhone 在蜂窝/酒店 WiFi 下载最新订阅。  
2. 打开 AI/Telegram/GitHub 各一个典型页面。  
3. 对照 `SUBSCRIPTION_HIT_TEMPLATE.md`，把命中写入 `subscription-hits/<yyyymmdd>/hits.csv`。

---

## 3. 紧急恢复（按故障类型）

### 3.1 全网代理不可用

1. 确认 VPS 健康：  
   ```
   ssh vps systemctl status sing-box
   ssh vps journalctl -u sing-box -n 100
   ```
2. VPS sing-box 崩溃：回滚到上一版配置  
   ```
   cp /etc/sing-box/config.json.bak.<ts> /etc/sing-box/config.json
   systemctl restart sing-box
   ```
3. 若仍不可用：  
   ```
   sudo ROLLBACK=1 bash /root/network-audit-2026Q2/tune_vps_kernel.sh
   systemctl restart sing-box
   ```

### 3.2 客户端（Mac/iPhone/PC）突然慢

1. 切订阅回 baseline 哈希（`SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md` 上一版）。  
2. 若 TUN 模式开启，临时关闭改走 HTTP 代理。  
3. 在 Clash 面板把 `自动选择` 临时换回 `US-Seattle-Reality`（单节点）。

### 3.3 ExitNode 规则失效

```
sudo /root/network-audit-2026Q2/apply_exitnode_rules_safe.sh rollback
sudo /root/network-audit-2026Q2/apply_exitnode_rules_safe.sh apply
```

### 3.4 Tailscale 出站回路（Exit Node loop）

```
tailscale down
ip rule list | grep fwmark
ip route show table 100
# 若有残留 fwmark/table 100 规则，先用 apply_exitnode_rules_safe.sh rollback 清理
tailscale up --advertise-exit-node --accept-routes=false
```

### 3.5 Freesky 叠加层故障

1. 在 ASUS 上**临时禁用** VPS 直连策略路由（Merlin 面板关闭 Routing Rule）。  
2. 观察 15 分钟，确认全家恢复上网。  
3. 恢复后重新打开策略路由，若仍异常，按 `asus/policy_route_vps_bypass.md` §6 回滚。

---

## 4. 变更管理

1. 所有线上变更先在 `network-audit-2026Q2/` 里产生产物（脚本/配置）。  
2. 部署前做 `rule_fingerprint.sh snapshot pre-change`。  
3. 部署后做 `rule_fingerprint.sh snapshot post-change`，`latest-diff` 附到 `P2_EXECUTION_LOG_2026-04-20.md`。  
4. 配置变更写入发布清单：`SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md`。  
5. 每季度做一次**整体演练**：在 UAT 时间窗故意让 VPS / ExitNode / Freesky 三者各故障 10 分钟，验证 Runbook 的恢复路径。

---

## 5. 关键入口一览

| 场景 | 入口 |
|---|---|
| 单一事实源 | `network-audit-2026Q2/CURRENT_SOURCE_OF_TRUTH.md` |
| 规则下发/回滚 | `network-audit-2026Q2/apply_exitnode_rules_safe.sh` |
| 规则漂移 | `network-audit-2026Q2/rule_fingerprint.sh` / `remote_rule_fingerprint.sh` |
| 事实源参数 | `network-audit-2026Q2/network_facts.env` |
| VPS 调优 | `network-audit-2026Q2/tune_vps_kernel.sh` + `configs/sing-box-config.tuned.json` |
| ExitNode 调优 | `network-audit-2026Q2/tune_exitnode_kernel.sh` |
| ASUS 旁路 | `network-audit-2026Q2/asus/` |
| 基线采集 | `network-audit-2026Q2/bench_throughput.sh` |
| 订阅发布 | `network-audit-2026Q2/SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md` |
| 移动实测 | `network-audit-2026Q2/run_mobile_compare.sh` |
