# CURRENT SOURCE OF TRUTH

本轮网络审计与重构的唯一入口（当前生效）：

## 交付报告

1. `network-audit-2026Q2/NETWORK_GLOBAL_AUDIT_DIFF_REPORT_2026-04-20_v1.md`
2. `network-audit-2026Q2/NETWORK_GLOBAL_P0_CANDIDATES_2026-04-20_v1.md`
3. `network-audit-2026Q2/NETWORK_REMEDIATION_EXECUTION_SHEETS_2026-04-20_v1.md`
4. `network-audit-2026Q2/P0_EXECUTION_LOG_2026-04-20.md`
5. `network-audit-2026Q2/P0_COMPLETION_REPORT_2026-04-20.md`
6. `network-audit-2026Q2/P1_EXECUTION_LOG_2026-04-20.md`
7. `network-audit-2026Q2/P2_ROOT_CAUSE_ANALYSIS_2026-04-20.md`
8. `network-audit-2026Q2/P2_EXECUTION_LOG_2026-04-20.md`
9. `network-audit-2026Q2/UNIFIED_OPS_RUNBOOK_2026-04-20.md`

## 运维事实源与入口脚本

- IP / 端口事实源: `network-audit-2026Q2/network_facts.env`
- 规则下发单一入口（平台感知 + 回滚）: `network-audit-2026Q2/apply_exitnode_rules_safe.sh`
- 规则漂移检测（本机）: `network-audit-2026Q2/rule_fingerprint.sh`
- 规则漂移检测（远端驱动）: `network-audit-2026Q2/remote_rule_fingerprint.sh`
- 订阅发布清单: `network-audit-2026Q2/SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md`
- 订阅命中验收模板: `network-audit-2026Q2/SUBSCRIPTION_HIT_TEMPLATE.md`
- 订阅规则覆盖校验: `network-audit-2026Q2/verify_rule_hit_coverage.sh`
- 重启自恢复 Runbook: `network-audit-2026Q2/RESTART_RECOVERY_GUIDE_2026-04-20.md`
- 移动实测 Runbook: `network-audit-2026Q2/MOBILE_MEASUREMENT_RUNBOOK_2026-04-20.md`
- 移动实测对比封装: `network-audit-2026Q2/run_mobile_compare.sh`
- 移动证据完整性校验: `network-audit-2026Q2/check_mobile_evidence.sh`
- 健康检查（事实源驱动）: `network-audit-2026Q2/proxy-health-check.sh`

## 平台部署工件

- Armbian / systemd: `network-audit-2026Q2/systemd/mihomo-exitnode-rules.service`
- OpenWrt / procd: `network-audit-2026Q2/openwrt/etc-init.d-mihomo-exitnode`

## 性能治理（P2）产物

- VPS 调优脚本: `network-audit-2026Q2/tune_vps_kernel.sh`
- ExitNode 调优脚本: `network-audit-2026Q2/tune_exitnode_kernel.sh`
- 基线采集: `network-audit-2026Q2/bench_throughput.sh`
- VPS sing-box 性能配置: `network-audit-2026Q2/configs/sing-box-config.tuned.json`
- Clash 订阅性能配置: `network-audit-2026Q2/configs/clash-subscription.tuned.yaml`
- ASUS Freesky 旁路策略: `network-audit-2026Q2/asus/policy_route_vps_bypass.md`
- ASUS MSS clamp: `network-audit-2026Q2/asus/mss_clamp_asus.sh`

## 仓库结构 / 同步（2026-04-20 归档后）

- 仓库唯一入口（新）: `../README.md`
- 凭据主索引: `../secrets/CREDENTIALS_MASTER_2026-04-20.md`（永不入 git）
- 历史归档: `../_archive_legacy_2026-04-20/`（见其 `README_ARCHIVE.md`；`.gitignore` 排除）
- GitHub 同步: `../sync_to_github.sh`（一键）；细节 `network-audit-2026Q2/GITHUB_SYNC_2026-04-20.md`
- 归档执行日志: `network-audit-2026Q2/ARCHIVE_AND_SYNC_LOG_2026-04-20.md`

## 规则

- 若仓库内历史文档与以上文件冲突，以本目录文件为准。
- 后续新增执行结果、修复记录、性能对比，一律追加到本目录。
- 凡涉及账户/密码/私钥的改动一律改 `../secrets/`，不写进本目录的任何脚本/配置。
