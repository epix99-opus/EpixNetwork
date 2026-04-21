# 设计初衷还原与现状偏差报告（第一版）

**日期**: 2026-04-20  
**范围**: 家庭网络 + 跨地域访问 + 代理/VPN 架构（全局只读审计）  
**审计方式**: 仓库静态证据审计（未执行线上改动）

---

## 1. 原始目标矩阵（设计初衷还原）

| 目标维度 | 原始目标 | 设计实现意图 |
|---|---|---|
| 本地设备全球访问 | Mac/PC/iPad/iPhone/IoT 在家庭 LAN 下稳定全球访问 | 以 `backup-gateway`/`EpixNAS` 作为网关与备用链路，向终端提供代理与分流能力 |
| 移动设备外网接入家网服务 | iPhone/iPad/笔记本在 5G/外网下可访问 NAS/WebDAV/管理面 | 基于 Tailscale tailnet + Exit Node 进入家网，再按规则出海或直连内网服务 |
| 家庭出口与 VPS 出口分层 | 兼顾速度、稳定、可用性与抗故障 | 三层出口：VLESS/HY2 主力、WG 家宽隧道降级、FreeSky 备用 |
| 订阅发布与多端消费 | 配置统一发布，多客户端可消费 | VPS 发布订阅，客户端（mihomo/clash/路由/手机）按模板导入并命中规则 |

主要证据: `NET_PLAN_2026-04-13/NETWORK_TOPOLOGY.md`, `NET_PLAN_2026-04-13/NET_PLAN_FINAL.md`, `NET_PLAN_2026-04-13/NET_PLAN_FINAL_v2.md`, `NET_PLAN_2026-04-18_RUNBOOK/NETWORK_RUNBOOK_2026-04-18.md`, `contaboVPS/vpn-service/README.md`, `EXIT_NODE_SETUP.md`

---

## 2. 设备角色边界（职责与非职责）

| 设备 | 角色边界（应做） | 角色边界（不应做） |
|---|---|---|
| EpixNAS（树莓派/OpenWrt） | 本地服务承载（Syncthing/WebDAV/DB）、备用代理/Exit Node、健康检查与故障切换 | 不作为唯一公网主出口控制面 |
| backup-gateway（小主机/Armbian） | 家庭代理主网关、Tailscale Exit Node 主承载、透明代理执行面 | 不承担订阅发布权威源 |
| ContaboVPS（sing-box/WG/Tailscale） | 公网主出口（VLESS/HY2）、WG 对端、订阅发布、远程入口控制面 | 不承载家庭内网业务主职责 |
| 家庭路由器 + FreeSky/5G | 家网基础网关与备用上行入口 | 不直接承担复杂代理编排 |

---

## 3. 架构对照图

### 3.1 原始目标架构图（To-Be）

```mermaid
flowchart LR
  localDevices[LocalDevices_Mac_PC_iPad_iPhone_IoT]
  mobileDevices[MobileDevices_5G]
  backupGateway[backupGateway_MainGateway]
  epixNas[EpixNAS_BackupGateway_ServiceHost]
  contaboVps[ContaboVPS_Exit_Subscription]
  homeRouter[HomeRouter_FreeSky]

  localDevices --> backupGateway
  localDevices --> epixNas
  mobileDevices -->|"Tailscale_ExitNode"| backupGateway
  mobileDevices -->|"Tailscale_ExitNode_Fallback"| epixNas

  backupGateway -->|"VLESS2053_HY28443"| contaboVps
  epixNas -->|"VLESS2053_HY28443"| contaboVps
  backupGateway -->|"WG_Home_Fallback"| contaboVps
  backupGateway --> homeRouter
  epixNas --> homeRouter

  contaboVps -->|"Subscription_Distribution"| localDevices
  contaboVps -->|"Subscription_Distribution"| mobileDevices
```

### 3.2 当前实际架构图（As-Is，按仓库现有证据）

```mermaid
flowchart LR
  lanClients[LANClients]
  wanClients[5G_ExternalClients]
  backupGateway228[backupGateway_192_168_50_228]
  epixNas2[EpixNAS_192_168_50_2]
  contabo85[ContaboVPS_85_239_237_72]
  mixedDocs[Docs_226_and_228_Coexist]

  lanClients --> backupGateway228
  lanClients --> epixNas2
  wanClients -->|"Tailscale_ExitNode_TestFramework_Exists"| backupGateway228
  wanClients -->|"Tailscale_ExitNode_TestFramework_Exists"| epixNas2

  backupGateway228 -->|"iptables_REDIRECT_TPROXY_Scripts"| contabo85
  epixNas2 -->|"iptables_plus_nft_TPROXY_Scripts"| contabo85
  contabo85 -->|"sing-box_VLESS2053_HY28443_plus_WARP40000"| contabo85
  mixedDocs --> backupGateway228
```

---

## 4. 全面一致性审计（六维）

## 4.1 配置一致性
- `NAS-VPN/config.yaml` 与 `NAS-VPN/config.remote.yaml` 存在分叉（且前者标注 deprecated），端口/DNS/代理字段并不一致。
- 客户端订阅族存在多变体：`contabo2.yaml`、`contabo3.yaml`、`clash-subscription.yaml`、`*_副本.yaml`、`ios16-*`、`mihomo最优解*`。
- `sing-box/config.json` 引入 `warp` 出站 (`127.0.0.1:40000`)，但不同文档对其定位与依赖说明不完全统一。

## 4.2 规则一致性
- 规则集命名与分组存在漂移（如 `twitter` vs `social`）。
- AI/Telegram/开发域名规则在不同配置文件覆盖粒度不同，可能导致同域名在不同客户端命中不同策略。
- 通用模板型配置与 Contabo 专用配置混放，易误用。

## 4.3 启动一致性
- systemd 从 `/etc/sing-box` 启动，仓库与线上路径天然双源，存在“改仓库未生效”风险。
- Exit Node 脚本分为 Armbian 版（iptables+TPROXY）与 OpenWrt 版（iptables+nft TPROXY），跨设备误执行风险高。
- `check_exit_nodes.sh` 依赖硬编码节点名，节点重命名后可能误报。

## 4.4 版本一致性
- 多份 `_副本` 与按时间命名配置共存，当前“权威版本”不唯一。
- 旧口径（如 443 相关兼容）与新口径（2053/8443）并存，迁移状态未完全收敛。

## 4.5 文档一致性
- `NETWORK_TOPOLOGY.md` 与 `NETWORK_RUNBOOK_2026-04-18.md` 对 backup-gateway LAN IP（226/228）出现时间切换；并非冲突本身，但统一口径未固化。
- 多份报告并存且部分带“草稿/待验证”状态，容易被误作为“当前事实”。

## 4.6 订阅链一致性
- 订阅源 -> 模板 -> 客户端生效链路在仓库中存在多个入口，缺少单一“生产发布清单”。
- 订阅模板与脚本能力存在，但“当前生效客户端清单+校验结果”在文档层不闭环。

---

## 5. 场景覆盖结论（只读证据）

### A. 本地场景（家庭 LAN）
- 已有证据: 有代理链路、规则、故障切换脚本、历史修复报告。
- 关键缺口: 近期统一时点（同一 session）下的端到端验证产物不足，难以确认“当前即稳定”。

### B. 移动场景（5G/外网）
- 已有证据: 诊断流水线完整（四场景 + 三段分解），双 Exit Node 在 tailnet 可见。
- 关键缺口: `diagnostics/iphone5g_exitnode` 报告模板仍待填，缺少完整实测矩阵输出文件，根因尚未定稿。

### C. 转发与订阅场景
- 已有证据: VPS 转发/开关脚本与订阅配置体系存在。
- 关键缺口: 缺少同批次“订阅已被客户端成功消费并命中规则”的统一验收证据。

---

## 6. 关键偏差摘要（第一版）

1. **配置基线未收敛**：多版本并行且权威源不唯一。  
2. **文档口径未收敛**：同一资产（尤其 backup-gateway 地址）在不同文档阶段性变化，未做统一“当前事实源”标记。  
3. **移动端验收未闭环**：诊断框架完备，但关键实测数据缺失导致 P0 结论无法封板。  
4. **订阅链可用性证明不足**：有模板和脚本，但缺“发布-消费-命中”的同批次证据链。  
5. **规则与脚本存在历史兼容层**：对稳定性有帮助，但长期维护复杂度上升。

---

## 7. 下一步（待你确认后执行）

- 先按 P0 可用性问题执行最小改动修复，再做 P1/P2 收敛与优化。
- 每项修复均遵循：`验证命令 -> 通过标准 -> 回滚命令` 三联闭环。
- 以单一“权威配置与文档入口”收敛全局版本漂移。

