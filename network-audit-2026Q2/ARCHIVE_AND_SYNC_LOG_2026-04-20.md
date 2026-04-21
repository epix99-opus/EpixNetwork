# 归档与 GitHub 同步执行日志

**日期**: 2026-04-20  
**操作人**: agent  
**目标**: 未来维护本项目时不再需要去搜索旧文档、旧脚本、旧配置；凭据独立集中；最新有效产物同步到 GitHub `EpixNetwork`。

---

## 一、最终目录结构（仓库根 `/Users/epix/Dev/TraeDev/contabo/`）

```
.
├── README.md                       # 唯一入口
├── .gitignore                      # 排除 secrets/、_archive_legacy_*、.trae/
├── sync_to_github.sh               # 一键同步脚本
├── network-audit-2026Q2/           # 正式产物（会推到 GitHub）
├── secrets/                        # 所有账户/密码/密钥（本地, 不入 git）
│   └── CREDENTIALS_MASTER_2026-04-20.md  # 凭据主索引
├── _archive_legacy_2026-04-20/     # 历史文档/脚本/配置（本地, 不入 git）
│   └── README_ARCHIVE.md           # 归档索引 + 替代位置映射
└── .trae/                          # IDE 缓存（不入 git）
```

## 二、凭据抽取清单（全部拷至 `secrets/`）

| 原位置 | secrets/ 下的文件 | 权限 |
|---|---|---|
| `contaboVPS/project-docs/secrets/router_asus.txt` | `router_asus.txt` | 0600 |
| `contaboVPS/project-docs/secrets/wifi_freesky.txt` | `wifi_freesky.txt` | 0600 |
| `contaboVPS/project-docs/secrets/pi_login.txt` | `pi_login.txt` | 0600 |
| `contaboVPS/project-docs/secrets/pi_ssh_key` | `pi_ssh_key` | 0600 |
| `contaboVPS/project-docs/secrets/tailscale_notes.txt` | `tailscale_notes.txt` | 0600 |
| `contaboVPS/project-docs/secrets/knowledge_hub.env` | `knowledge_hub.env` | 0600 |
| `contaboVPS/vpn-service/server-config/secrets/vpn-secrets.env` | `vpn-secrets.env` | 0600 |
| `.agent_pi_key` / `.agent_pi_key.pub` | `agent_pi_key` / `agent_pi_key.pub` | 0600 / 0644 |
| `HA-VPN-NAS/HA 盒子账户密码等补充信息.md ` | `HA_BOX_CREDENTIALS_NOTES.md` | 0644 |
| `HA-VPN-NAS/CREDENTIAL_REFERENCE.md` | `HA_CREDENTIAL_REFERENCE.md` | 0644 |
| 新建（从各来源汇总） | **`CREDENTIALS_MASTER_2026-04-20.md`** | 0644 |

## 三、归档项清单（移入 `_archive_legacy_2026-04-20/`）

目录：
- `AGENT-NETWORK/`、`HA-VPN-NAS/`、`NAS-VPN/`、`NET_PLAN_2026-04-13/`、`NET_PLAN_2026-04-18_RUNBOOK/`、`Obsidian-sync/`、`contaboVPS/`、`diagnostics/`、`project-docs/`、`results/`

顶层脚本 / 报告 / 配置：
- `EXIT_NODE_FIX_REPORT_2026-04-14.md`、`EXIT_NODE_SETUP.md`、`PROJECT_STATUS_REPORT_2026-04-14.md`
- `apply-exit-node-iptables.sh`、`apply-exit-node-iptables-epixnas.sh`、`rollback-exit-node-iptables.sh`、`rollback-exit-node-iptables-epixnas.sh`
- `mihomo-config-updated.yaml`、`proxy-health-check.sh`

其它残留：
- `.agent_pi_key`、`.agent_pi_key.pub`（凭据已拷走，原件也一并归档）
- `.DS_Store`、`"$STATE_FILE"`（zsh 误创建）

每项的替代位置见 `_archive_legacy_2026-04-20/README_ARCHIVE.md`。

## 四、`.gitignore` 规则

```
secrets/
_archive_legacy_2026-04-20/
.trae/
.DS_Store
"$STATE_FILE"
$STATE_FILE
*.tmp
*.log
```

`sync_to_github.sh` 在 commit 前还做一次 `git ls-files --cached | grep -E '^(secrets/|_archive_legacy_|\.trae/)'` 二次校验，任何一道失守就中止。

## 五、GitHub 同步（由用户在本机终端运行）

**原因**：agent 工作沙箱不允许写 `.git/hooks/` 与 `.git/config`，无法在 agent 侧完成 `git init`；故把这一步封装成本地一键脚本。

```bash
cd /Users/epix/Dev/TraeDev/contabo
bash sync_to_github.sh
```

脚本行为（见文件内注释）：
1. 校验 `gh auth status`；失效时拉起 `gh auth login -h github.com`
2. `git init` + `main` 分支（如已有 `.git` 则复用）
3. 二次校验 `.gitignore` 包含 `secrets/` 与 `_archive_legacy_`
4. `git add .gitignore README.md network-audit-2026Q2`（不加 secrets/archive）
5. 暂存后再用 `git ls-files --cached | grep -E '^(secrets/|_archive_legacy_|\.trae/)'` 拦截泄漏
6. `git commit` → `gh repo create EpixNetwork --private --source=. --push`
7. 若远端 `EpixNetwork` 已存在则复用并 `git push -u origin main`

## 六、执行后的验证

运行 `sync_to_github.sh` 后，在本机执行：
```bash
cd /Users/epix/Dev/TraeDev/contabo
git ls-files --cached | awk -F/ '{print $1}' | sort -u
# 期望只看到:
#   .gitignore
#   README.md
#   network-audit-2026Q2

git ls-files --cached | grep -E '^(secrets/|_archive_legacy_|\.trae/)' && echo FAIL || echo OK

gh repo view EpixNetwork --web   # 远端只含上面 3 类路径
```

## 七、agent 已完成 / 待用户完成

| 项 | 状态 |
|---|---|
| 旧文档/脚本/配置归档 | ✅ agent 完成（33MB 已落 `_archive_legacy_2026-04-20/`） |
| 凭据抽取 & 主索引 | ✅ agent 完成（`secrets/` 64KB） |
| 新根 README / .gitignore | ✅ agent 完成 |
| `sync_to_github.sh` | ✅ agent 完成（语法校验通过） |
| `git init` + 首次 commit + push | ⏳ **需用户在本机运行** `bash sync_to_github.sh` |
| gh 重新认证 | ⏳ 当前 keyring token 已失效，脚本会自动拉起 `gh auth login` |
