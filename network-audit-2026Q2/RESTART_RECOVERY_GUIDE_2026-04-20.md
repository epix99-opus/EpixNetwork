# P1-R 重启自恢复固化指南

**日期**: 2026-04-20  
**目标**: 在 backup-gateway（Armbian）与 EpixNAS（OpenWrt）上固化“Tailscale Exit Node 规则自恢复 + 可回滚”  
**单一入口**: `network-audit-2026Q2/apply_exitnode_rules_safe.sh`

---

## 1. backup-gateway（Armbian / systemd）

### 1.1 部署步骤

```
# 假设仓库或镜像部署到 /opt/contabo
sudo install -m 0644 network-audit-2026Q2/systemd/mihomo-exitnode-rules.service \
    /etc/systemd/system/mihomo-exitnode-rules.service
sudo systemctl daemon-reload
sudo systemctl enable --now mihomo-exitnode-rules.service
```

### 1.2 验证命令

```
systemctl is-enabled mihomo-exitnode-rules.service
systemctl status mihomo-exitnode-rules.service
iptables -t nat -S MIHOMO-EXIT | head
iptables -t mangle -S TS-EXIT-UDP | head
ip rule show | grep fwmark
ip route show table 100
```

**通过标准**:
- `is-enabled` 返回 `enabled`
- `status` 为 `active (exited)` 且上一次 ExitCode=0
- `MIHOMO-EXIT` 与 `TS-EXIT-UDP` 链存在且命中 REDIRECT/TPROXY 目标
- `ip rule` 含 `fwmark 0x1 lookup 100`

### 1.3 回滚命令

```
sudo systemctl stop mihomo-exitnode-rules.service     # 调用 rollback
sudo systemctl disable mihomo-exitnode-rules.service  # 关闭自启
```

**回滚通过标准**: `iptables -t nat -S MIHOMO-EXIT` 与 `iptables -t mangle -S TS-EXIT-UDP` 都无输出（或返回不存在）。

---

## 2. EpixNAS（OpenWrt / procd）

### 2.1 部署步骤

```
scp network-audit-2026Q2/openwrt/etc-init.d-mihomo-exitnode root@<EpixNAS>:/etc/init.d/mihomo-exitnode
ssh root@<EpixNAS> "chmod +x /etc/init.d/mihomo-exitnode && /etc/init.d/mihomo-exitnode enable && /etc/init.d/mihomo-exitnode start"
```

### 2.2 验证命令

```
/etc/init.d/mihomo-exitnode enabled && echo ENABLED
pgrep -af apply_exitnode_rules_safe.sh || echo "one-shot mode, inspect chains:"
iptables -t nat -S MIHOMO-EXIT | head
nft list ruleset | grep -A3 TS-EXIT-UDP | head
```

**通过标准**: 与 Armbian 一致，且 OpenWrt 下使用 `nft` 的 UDP TPROXY 链已生成。

### 2.3 回滚命令

```
ssh root@<EpixNAS> "/etc/init.d/mihomo-exitnode stop && /etc/init.d/mihomo-exitnode disable"
```

---

## 3. 变更前后关键差异

| 项 | 当前（As-Is） | 目标（To-Be） |
|---|---|---|
| Exit Node 规则来源 | 手动 `bash apply-exit-node-iptables*.sh` | `apply_exitnode_rules_safe.sh` 单一入口 |
| 重启后是否自恢复 | 依赖 `rc.local` / 手动 | systemd/procd 托管 |
| 回滚入口 | 多份不同脚本 | `ACTION=rollback` 统一入口 |
| 指纹校验 | 无 | P1-D 配合指纹差分 |

---

## 4. 安全开关（对齐 P0-03）

- `apply_exitnode_rules_safe.sh` 若检测到平台为 `unknown` 将直接退出码 2，拒绝下发。  
- systemd/procd 单元均设置了失败重启（Armbian `Restart=on-failure`，OpenWrt `respawn 3600 5 0`），失败不会无限重试。
