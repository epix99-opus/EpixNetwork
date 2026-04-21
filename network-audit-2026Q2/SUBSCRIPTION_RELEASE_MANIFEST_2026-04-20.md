# 订阅发布清单（P0-04）

**状态**: 当前生效候选  
**日期**: 2026-04-20

## Canonical 发布文件

- 路径: `contaboVPS/vpn-service/client-subscription/clash-subscription.yaml`
- SHA-256: `dcd90da373656b29afaf7994848e1239b0a0d9f1bc60ac1823c2305daddc82bc`
- 规则覆盖校验: `network-audit-2026Q2/verify_rule_hit_coverage.sh` → PASS（2026-04-20）

## 同仓库其他订阅文件（非发布源，参考/归档）

| 文件 | SHA-256 | 用途 |
|---|---|---|
| `contaboVPS/vpn-service/client-subscription/contabo2.yaml` | `b29dd1b02866daf104690a2007461f891d354500125916f3e35bd5f1d7d55272` | 历史版本 |
| `contaboVPS/vpn-service/client-subscription/contabo3.yaml` | `4e46549c45f148c576410f93fc686775326d0ca9128074cff8449f398455fefd` | 历史版本 |
| `NAS-VPN/config.remote.yaml` | `dd1b9d97d6a0b009aea1785b63c3266a6e4a3a2ef5b41b9a27bce53d38c61ca1` | NAS 远程配置 |
| `NAS-VPN/config.yaml` | `4d87fe74ec658b4ac2b7721c0de659639fa74cb2b7db353fa2b8ad859c666a58` | 已标注 deprecated |
| `mihomo-config-updated.yaml` | `c4ff9f8f0fa7d56c605179b180e98a6f69a812897f42a8fef3d6ee477a77c908` | 临时编辑版本 |

## 发布规范

1. 发布入口只认 Canonical 文件。  
2. 发布前必须运行 `verify_rule_hit_coverage.sh`，且结果为 PASS。  
3. 任何改动必须在本文件追加新哈希并保留上一版哈希作为回滚目标。  
4. 客户端命中验收在线上环境补录到 `P0_EXECUTION_LOG_2026-04-20.md`。

## 回滚策略

- 回滚目标: 保留 Canonical 文件历史哈希链。  
- 回滚命令（发布端）:
  ```
  cp clash-subscription.yaml.bak.<timestamp> clash-subscription.yaml
  shasum -a 256 clash-subscription.yaml
  ```
- 回滚通过标准: 新哈希与上一已验收版本一致，且客户端可正常拉取并导入。
