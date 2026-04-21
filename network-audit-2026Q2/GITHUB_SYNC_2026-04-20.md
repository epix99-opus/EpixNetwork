# GitHub 同步手册 — EpixNetwork

**日期**: 2026-04-20  
**目标远端**: `https://github.com/<your-user>/EpixNetwork`  
**本地仓**: `/Users/epix/Dev/TraeDev/contabo`

## 零、一键脚本（推荐）

```bash
cd /Users/epix/Dev/TraeDev/contabo
bash sync_to_github.sh
```

脚本会：
1) 检查 `gh` 登录态，必要时拉起 `gh auth login`
2) `git init` / 复用现有 `.git`
3) 暂存 `README.md` + `.gitignore` + `network-audit-2026Q2/`，并二次校验未混入 `secrets/` 或 `_archive_legacy_*`
4) commit
5) `gh repo create EpixNetwork --private --source=. --push`（或复用已存在的同名仓）
6) 推送 `main`

以下手动流程仅作备份方案。

---

## 一、推送前自检

```bash
cd /Users/epix/Dev/TraeDev/contabo
git status --short
git check-ignore -v secrets/CREDENTIALS_MASTER_2026-04-20.md   # 必须命中 .gitignore
git check-ignore -v _archive_legacy_2026-04-20/README_ARCHIVE.md # 必须命中 .gitignore
```

若 `secrets/` 或 `_archive_legacy_2026-04-20/` 出现在 `git status` 未追踪区，**立即停止**并检查 `.gitignore`。

## 二、首次同步步骤（gh 已安装）

```bash
cd /Users/epix/Dev/TraeDev/contabo

# 1) 重新认证 gh（当前 keyring token 失效）
gh auth login -h github.com            # 按提示完成 OAuth / PAT

# 2) 建空仓并推送
gh repo create EpixNetwork --private --source=. --remote=origin --push \
  --description "Home network + cross-region + proxy/VPN. 2026Q2 audit canonical."

# 3) 校验
gh repo view EpixNetwork --web
```

## 三、手动模式（不用 gh）

```bash
cd /Users/epix/Dev/TraeDev/contabo
git branch -M main
git remote add origin git@github.com:<your-user>/EpixNetwork.git
git push -u origin main
```

## 四、后续迭代

1. 每次改完 `network-audit-2026Q2/` → 更新 `CURRENT_SOURCE_OF_TRUTH.md` → commit → `git push`。
2. 账号/密码变更写到 `secrets/CREDENTIALS_MASTER_2026-04-20.md`，**不进仓**。
3. 若误把 secrets 加进暂存：`git rm --cached -r secrets/` 后重新 commit。

## 五、仓内含

GitHub 仓库只会包含：

```
.
├── README.md
├── .gitignore
└── network-audit-2026Q2/
    ├── *.md
    ├── network_facts.env
    ├── configs/
    │   ├── sing-box-config.tuned.json
    │   └── clash-subscription.tuned.yaml
    ├── scripts/
    ├── tools/
    ├── asus/
    ├── systemd/
    ├── procd/
    └── results/   (指纹和 bench 基线；原始 raw/ 被忽略)
```

`secrets/` 和 `_archive_legacy_2026-04-20/` **绝不上传**。
