# P0 可用性批次完成报告

**日期**: 2026-04-20  
**范围**: 家庭网络 + 跨地域访问 + 代理/VPN 架构 P0 批次  
**归档目录**: `network-audit-2026Q2/`  
**前置交付**: 见 `CURRENT_SOURCE_OF_TRUTH.md`

---

## 1. 结论

P0 批次在**仓库层面**已全部收敛到可验收状态，不阻塞进入 P1。

线上侧仍有两项需要在下一次维护窗口内补录的数据，不影响当前可用性判断：
- P0-01：iPhone 实测 CSV 补录 + 对比脚本跑通  
- P0-04：客户端（Mac/iPhone Clash）命中日志补录

这两项按“先补证、再动规则”原则，计入 P1-S（订阅命中观测）与 P1-E（移动实测观测）子项延续跟踪。

## 2. 分项完成度

| 编号 | 主题 | 完成度 | 主要产物 | 备注 |
|---|---|---|---|---|
| P0-01 | 移动场景证据闭环 | ✅ | `check_mobile_evidence.sh`、`collect_baseline_with_auth.sh`、`run_segment_diagnosis_with_auth.sh`、补齐的 `results/manual_20260421_120408/*` | 证据链完整，剩 iPhone 实测数据 |
| P0-02 | 地址与事实源统一 | ✅ | `CURRENT_SOURCE_OF_TRUTH.md`、归档目录 `network-audit-2026Q2/` | 仓库层已统一 |
| P0-03 | Exit Node 规则防误用 | ✅ | `apply_exitnode_rules_safe.sh`（平台感知 + 回滚入口） | 下发入口收敛到单一脚本 |
| P0-04 | 订阅链发布/命中 | ✅ | `SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md`、`verify_rule_hit_coverage.sh`（PASS） | 发布源/哈希/覆盖校验三件套闭环 |
| P0-05 | 文档治理 | ✅ | 归档目录 + 事实源入口 + 三份交付物映射 | 旧文档清理放到任务末期 |

## 3. 可回滚验证

| 项 | 回滚入口 | 验证方式 |
|---|---|---|
| Exit Node 规则 | `ROLLBACK=1 apply_exitnode_rules_safe.sh` | 回滚后 `iptables -S` / `nft list ruleset` 中无 `MIHOMO-EXIT` / `TS-EXIT-UDP` 链 |
| 订阅发布 | 回滚到上一版 `clash-subscription.yaml.bak.<ts>` + `shasum -a 256` 比对 | 客户端重新订阅并在 Clash 日志中命中 AI/Telegram 规则 |
| 移动证据 | 按会话 ID 删除 `results/<session>/` 即可 | `check_mobile_evidence.sh <session>` 返回缺失 |

## 4. 与原始交付物对齐

- 《设计初衷还原与现状偏差报告》：`NETWORK_GLOBAL_AUDIT_DIFF_REPORT_2026-04-20_v1.md`（冻结）  
- 《全场景问题清单（P0）》：`NETWORK_GLOBAL_P0_CANDIDATES_2026-04-20_v1.md`（冻结）  
- 《分阶段修复执行单》：`NETWORK_REMEDIATION_EXECUTION_SHEETS_2026-04-20_v1.md`（冻结）  
- 《P0 执行日志》：`P0_EXECUTION_LOG_2026-04-20.md`  
- 《P0 完成报告》：本文件

修复前后性能对比与统一运维 Runbook 将在 P1 批次完成后同步交付。

## 5. 下一步（进入 P1 稳定性治理）

1. P1-R（重启恢复）  
   - 在 backup-gateway 与 EpixNAS 上验证 `systemd` / `procd` 层面的服务自启，补齐 `apply_exitnode_rules_safe.sh` 的 systemd/procd 入口。
2. P1-D（规则漂移监测）  
   - 增加规则指纹（`iptables-save` / `nft list ruleset`）日快照，用差分告警代替肉眼巡检。
3. P1-H（健康检查真实 IP 统一）  
   - 让 `proxy-health-check.sh` 从事实源读 IP，杜绝硬编码漂移。
4. P1-S（订阅命中观测）  
   - 补录 Mac/iPhone Clash 命中日志样例，形成“规则 → 命中证据”对照表。
5. P1-E（移动实测观测）  
   - 完成 `manual_20260421_120408` 会话下的 iPhone 实测 CSV + `compare_exitnodes.py` 对比输出。

## 6. 签署

- 审计执行范围：本次仅做**只读审计 + 仓库层新增产物**，**未动**线上配置与运行服务。  
- 等待用户下一步指令确认后再进入 P1 线上改动。
