# EpixNetwork — 家庭网络 / 跨地域访问 / 代理 VPN 架构

> 项目根目录。本 README 是未来维护的**唯一入口**。不要去 `_archive_legacy_2026-04-20/` 或仓外搜索。

## 目录结构

```
.
├── README.md                       # 本文件（唯一入口）
├── network-audit-2026Q2/           # 正式产物（文档 / 脚本 / 配置 / 结果）
├── secrets/                        # 账户 / 密码 / 密钥（本地, .gitignore 排除）
├── _archive_legacy_2026-04-20/     # 历史文档脚本（勿用，见目录内 README_ARCHIVE.md）
├── .gitignore
└── .trae/                          # IDE 状态（.gitignore 排除）
```

## 快速入口

| 想做什么 | 文件 |
|---|---|
| 看当前网络拓扑 | `network-audit-2026Q2/NETWORK_TOPOLOGY.md` |
| 看整体审计结论 | `network-audit-2026Q2/NETWORK_GLOBAL_AUDIT_DIFF_REPORT_2026-04-20_v1.md` |
| 30 分钟巡检 / 紧急恢复 | `network-audit-2026Q2/UNIFIED_OPS_RUNBOOK_2026-04-20.md` |
| 慢速三场景根因 | `network-audit-2026Q2/P2_ROOT_CAUSE_ANALYSIS_2026-04-20.md` |
| VPS 调优配置 | `network-audit-2026Q2/configs/sing-box-config.tuned.json` |
| 客户端订阅调优 | `network-audit-2026Q2/configs/clash-subscription.tuned.yaml` |
| Exit Node 规则脚本 | `network-audit-2026Q2/scripts/apply-exit-node-iptables-*.sh` |
| 凭据总索引 | `secrets/CREDENTIALS_MASTER_2026-04-20.md` |
| 当前事实（IP / 端口） | `network-audit-2026Q2/network_facts.env` |
| 单一真相 | `network-audit-2026Q2/CURRENT_SOURCE_OF_TRUTH.md` |

## 使用约定

1. **不修改 `_archive_legacy_2026-04-20/` 里任何文件**。它只作历史备案，6 个月后可整体删除。
2. **`secrets/` 从不进入 git**。任何脚本访问凭据都必须通过 `secrets/` 下的单文件。
3. **变更必须改 `network-audit-2026Q2/`**，并更新 `CURRENT_SOURCE_OF_TRUTH.md`。
4. **同步到 GitHub**：远端仓名 `EpixNetwork`。推送时只发 `network-audit-2026Q2/` + `README.md` + `.gitignore`；`secrets/` 与 `_archive_legacy_2026-04-20/` 均被 `.gitignore` 拦截，不会上传。

## 远端仓库

- 名称: `EpixNetwork`
- 一键同步: `bash sync_to_github.sh`（首次会触发 `gh auth login`，随后建私有仓并 push）
- 详细步骤: `network-audit-2026Q2/GITHUB_SYNC_2026-04-20.md`

> 说明：agent 工作环境沙箱不允许创建 `.git/`，因此 `git init + push` 需要你在本机终端运行 `sync_to_github.sh`。
> `secrets/` 与 `_archive_legacy_2026-04-20/` 已被 `.gitignore` 排除，脚本内部还有二次校验，任何一道失守就会中止。
