# P1 执行日志（稳定性治理批次）

**日期**: 2026-04-20  
**归档目录**: `network-audit-2026Q2/`  
**上游依赖**: P0 批次 PASS（见 `P0_COMPLETION_REPORT_2026-04-20.md`）

---

## P1-R 重启自恢复固化

### 动作
- 新增 systemd 单元：`network-audit-2026Q2/systemd/mihomo-exitnode-rules.service`
- 新增 OpenWrt procd 初始化脚本：`network-audit-2026Q2/openwrt/etc-init.d-mihomo-exitnode`
- 部署/验证/回滚操作手册：`network-audit-2026Q2/RESTART_RECOVERY_GUIDE_2026-04-20.md`

### 判定
- 单一下发入口 `apply_exitnode_rules_safe.sh` 已纳入 Armbian systemd 与 OpenWrt procd 托管，支持 `ExecStop/stop_service` 自动回滚。
- 通过标准与回滚命令均在 Runbook 中列出。
- 线上实际安装动作需要在维护窗口执行，此日志先记录“可安装状态已到位”。

---

## P1-D 规则漂移检测

### 动作
- 新增本地指纹快照/差分工具：`network-audit-2026Q2/rule_fingerprint.sh`
  - `snapshot [label]` / `diff <a> <b>` / `latest-diff`
  - 快照存放：`network-audit-2026Q2/fingerprints/<host>/<timestamp>[_label]/`
- 新增远端驱动：`network-audit-2026Q2/remote_rule_fingerprint.sh`
  - 通过 `sshpass` 拉取 backup-gateway / EpixNAS 的快照落库到本仓库
- 本机自检已跑通：`fingerprints/epix/20260421T215802Z_baseline-local/` 生成成功

### 判定
- 漂移检测闭环具备：采集 → 归档 → 差分 → 可 diff 到文件级。
- 下次维护窗口：对 backup-gateway 和 EpixNAS 各做一次 `snapshot pre-change` 与 `snapshot post-change`，并把差分结果附在 P1 阶段报告中。

---

## P1-H 健康检查事实源统一

### 动作
- 新增事实源文件：`network-audit-2026Q2/network_facts.env`
- 重写健康检查脚本：`network-audit-2026Q2/proxy-health-check.sh`
  - 从 `network_facts.env` 读取 IP/端口
  - 缺少字段时直接拒绝运行（`exit 2`），避免硬编码漂移

### 判定
- IP/端口不再散落在脚本正文，审计日已确认旧脚本（`./proxy-health-check.sh`）硬编码 `192.168.50.228` 的风险被隔离。
- 替换方式：线上用 `network-audit-2026Q2/proxy-health-check.sh` 覆盖旧路径，并将 `network_facts.env` 一并部署到同目录。
- 回滚方式：保留旧脚本作为 `.bak`，出现问题直接恢复。

---

## P1-S 订阅命中观测

### 动作
- 新增验收模板：`network-audit-2026Q2/SUBSCRIPTION_HIT_TEMPLATE.md`
- 新增日志 CSV 模板：`network-audit-2026Q2/subscription-hits/hits.csv.template`

### 判定
- Mac/iPhone 双端采集流程和 6 项关键域名的期望分组已写入模板，线上在一次维护窗口内按 URL 清单做一次命中采集即可。
- 采集结果写入日期目录后，P1-S 即可标记“线上已验收”。

---

## P1-E 移动端实测对比

### 动作
- 新增对比封装：`network-audit-2026Q2/run_mobile_compare.sh`
- 新增移动实测 Runbook：`network-audit-2026Q2/MOBILE_MEASUREMENT_RUNBOOK_2026-04-20.md`
- 本机烟测：基于 `results/manual_20260421_120408` 空 CSV，脚本返回 `STATUS: NEED_MORE_DATA`，文件已落档 `network-audit-2026Q2/mobile-compare/manual_20260421_120408/compare_result.json`

### 判定
- 5G 实测 → CSV → compare_exitnodes → JSON 归档，已贯通。
- 线上只需补填 iPhone CSV 就能拿到 `bottleneck_hint`，无需额外工具改动。

---

## P1 批次汇总

| 编号 | 主题 | 仓库层完成 | 线上补录项 |
|---|---|---|---|
| P1-R | 重启自恢复 | ✅ | 安装 systemd/procd 单元 |
| P1-D | 规则漂移 | ✅ | 执行 `snapshot` 收集两节点指纹 |
| P1-H | 健康检查事实源 | ✅ | 用新脚本替换旧脚本并部署 env |
| P1-S | 订阅命中 | ✅（模板） | 线上执行一次命中采集 |
| P1-E | 移动实测对比 | ✅（工具） | 线上按 Runbook 实测并跑 compare |

## 下一步

- 进入 P2 性能治理（MTU、队列、协议优先级）。  
- 在 P2 完成后产出《修复前后性能对比》和《统一运维 Runbook（30 分钟巡检 + 紧急恢复）》，对齐最终交付物。
