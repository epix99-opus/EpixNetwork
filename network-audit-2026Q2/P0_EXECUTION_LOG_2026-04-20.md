# P0 执行日志（进行中）

**日期**: 2026-04-20  
**执行范围**: P0 可用性批次（先补证，再最小改动）  
**归档目录**: `network-audit-2026Q2/`

---

## P0-01 移动场景证据闭环

### 已执行
- 新增检查脚本：`network-audit-2026Q2/check_mobile_evidence.sh`
- 执行命令：
  - `network-audit-2026Q2/check_mobile_evidence.sh manual_20260421_120408`

### 结果
- 已补齐：
  - `results/manual_20260421_120408/raw/mini_exitnode_baseline.txt`
  - `results/manual_20260421_120408/segments/vps_segments.txt`
  - `results/manual_20260421_120408/segments/rpi_exitnode_segments.txt`
  - `results/manual_20260421_120408/segments/mini_exitnode_segments.txt`
  - `results/manual_20260421_120408/iphone/iphone_speedtest_template.csv`
- 本地校验结果：
  - `network-audit-2026Q2/check_mobile_evidence.sh manual_20260421_120408` 返回 `PASS`

### 判定
- P0-01 基础证据链已补齐（通过）。
- 仍需人工填写 iPhone CSV 测速数据后运行对比脚本，才能产出最终瓶颈归因。

### 下一步（待执行）
- 采集补齐：
  - `bash diagnostics/iphone5g_exitnode/segment_diagnosis.sh`
  - 补录 iPhone 测速 CSV
  - `python3 diagnostics/iphone5g_exitnode/compare_exitnodes.py diagnostics/iphone5g_exitnode/results/<session>/iphone/iphone_speedtest_template.csv`

---

## P0-02 地址与事实源统一

### 已执行
- 建立唯一事实源入口：`network-audit-2026Q2/CURRENT_SOURCE_OF_TRUTH.md`
- 本轮输出统一归档目录：`network-audit-2026Q2/`

### 当前状态
- 完成文档入口统一（代码仓库层）。
- 尚未触发线上配置改动（符合“最小改动 + 先补证”策略）。

---

## P0-03 规则防误用

### 已执行
- 新增安全入口脚本：`network-audit-2026Q2/apply_exitnode_rules_safe.sh`
- 自动识别 openwrt / armbian 两种平台并分派到已验证的平台脚本
- 保留 `ROLLBACK=1` 入口，所有规则均可回滚

### 判定
- 已建立单一入口，下发风险收敛（通过）。
- 线上下发仍需在维护窗口执行，并记录回滚命令输出。

---

## P0-04 订阅链发布/命中闭环

### 已执行
- Canonical 发布文件固定为 `contaboVPS/vpn-service/client-subscription/clash-subscription.yaml`
- 记录 SHA-256：`dcd90da373656b29afaf7994848e1239b0a0d9f1bc60ac1823c2305daddc82bc`
- 全仓候选订阅文件完成 SHA-256 清点并记录到发布清单
- 新增静态规则覆盖校验脚本：`network-audit-2026Q2/verify_rule_hit_coverage.sh`
- 执行结果：PASS（AI/Telegram/开发/GEOIP/MATCH 七项必需规则全部命中）

### 判定
- 发布源、校验脚本、清单三件套落地（通过）。
- 客户端侧的真实命中记录（Mac/iPhone Clash 日志）仍需线上补录，计入 P1-S（订阅命中观测）。

---

## P0-05 文档治理

### 已执行
- 建立 `network-audit-2026Q2/CURRENT_SOURCE_OF_TRUTH.md` 作为唯一事实源入口
- 本轮所有新增审计产物统一落入 `network-audit-2026Q2/`
- 交付物映射：
  - 差异报告：`project-docs/reports/NETWORK_GLOBAL_AUDIT_DIFF_REPORT_2026-04-20_v1.md`
  - P0 清单：`project-docs/reports/NETWORK_GLOBAL_P0_CANDIDATES_2026-04-20_v1.md`
  - 执行单：`project-docs/plans/NETWORK_REMEDIATION_EXECUTION_SHEETS_2026-04-20_v1.md`
  - 本轮归档：`network-audit-2026Q2/`

### 判定
- 文档入口统一（通过）。
- 仓库层面的旧文档清理按用户指示推迟到“整体任务完成后”统一进行。

---

## P0 批次汇总

| 编号 | 主题 | 状态 | 备注 |
|---|---|---|---|
| P0-01 | 移动场景证据闭环 | PASS（待补录 iPhone CSV） | 需线上补录实测 |
| P0-02 | 地址与事实源统一 | PASS | 仓库层已收敛 |
| P0-03 | Exit Node 规则防误用 | PASS | 下发入口脚本已建立 |
| P0-04 | 订阅链发布/命中 | PASS（待补客户端命中） | 客户端命中记录计入 P1-S |
| P0-05 | 文档治理 | PASS | 清理放到任务末期 |

P0 可用性批次在仓库层面已全部收敛，不阻塞进入 P1。

