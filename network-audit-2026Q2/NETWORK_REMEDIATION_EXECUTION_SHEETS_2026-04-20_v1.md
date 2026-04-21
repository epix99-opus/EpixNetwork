# 分阶段修复执行单（含验证与回滚）

**日期**: 2026-04-20  
**适用范围**: EpixNAS / backup-gateway / ContaboVPS / 家庭路由与移动端  
**原则**: 最小改动优先；每一步必须可验证、可回滚

---

## 0. 执行前通用基线采集（必须）

- **验证命令**
  - `tailscale status`
  - `tailscale exit-node list`
  - `ss -tulpen | rg "2053|8443|51820|7890|7892|1053|18080|5432|5984"`
  - `iptables-save > /tmp/iptables.before.$(date +%F-%H%M%S).rules`
  - `nft list ruleset > /tmp/nft.before.$(date +%F-%H%M%S).rules`
- **通过标准**
  - 关键端口、关键节点状态可读取；基线文件生成成功。
- **回滚命令**
  - 不涉及改动，无需回滚。

---

## 1. P0 可用性修复批次

## P0-A 移动场景四象限闭环验证（先补证）

- **验证命令**
  - `bash diagnostics/iphone5g_exitnode/collect_baseline.sh`
  - `bash diagnostics/iphone5g_exitnode/segment_diagnosis.sh`
  - `python3 diagnostics/iphone5g_exitnode/compare_exitnodes.py diagnostics/iphone5g_exitnode/results/<session>/iphone/iphone_speedtest_template.csv`
- **通过标准**
  - `results/<session>/raw/` 中包含 `vps_baseline.txt`、`rpi_exitnode_baseline.txt`、`mini_exitnode_baseline.txt`。
  - `results/<session>/segments/` 包含三段诊断输出。
  - 对比 JSON 可得主瓶颈判定（非 pending）。
- **回滚命令**
  - 纯采集，无回滚；若数据异常仅删除本次 `results/<session>/`。

## P0-B Exit Node 链路规则一致化（按设备平台）

- **验证命令**
  - backup-gateway: `bash apply-exit-node-iptables.sh && iptables -t nat -L MIHOMO-EXIT -n -v`
  - EpixNAS: `bash apply-exit-node-iptables-epixnas.sh && nft list chain ip mangle TS-EXIT-UDP`
- **通过标准**
  - TCP REDIRECT 与 UDP TPROXY 规则命中计数可增长。
  - 排除规则含本地网段、tailnet、VPS 出口端口。
- **回滚命令**
  - backup-gateway: `bash rollback-exit-node-iptables.sh`
  - EpixNAS: `bash rollback-exit-node-iptables-epixnas.sh`

## P0-C 订阅链单一入口与命中验证

- **验证命令**
  - `sha256sum contaboVPS/vpn-service/client-subscription/clash-subscription.yaml`
  - `curl -fsSL http://<vps-subscription-endpoint>/clash-subscription.yaml -o /tmp/sub.yaml`
  - 客户端导入后查看策略命中统计（UI 或日志）。
- **通过标准**
  - 发布端文件哈希与客户端拉取哈希一致。
  - 关键规则（AI/Telegram/开发）在目标流量下发生命中。
- **回滚命令**
  - 发布端回切到上一版哈希文件（保留 `*.bak` 与 `SHA256SUMS.txt` 记录）。

---

## 2. P1 稳定性治理批次

## P1-A 启动与重启恢复一致性

- **验证命令**
  - `systemctl is-enabled sing-box && systemctl is-active sing-box`
  - 重启后复核：`iptables -t nat -L -n -v`、`nft list ruleset`、`tailscale status`
- **通过标准**
  - 重启后关键服务自启动，关键规则可自动恢复。
- **回滚命令**
  - 恢复至前一版 systemd/启动脚本；导入 `/tmp/*before*.rules`。

## P1-B 文档与运行态收敛

- **验证命令**
  - 逐项核对 runbook 中 IP/端口/命令与现场一致。
  - 建立并检查单一事实源文档入口。
- **通过标准**
  - 运维仅需一个入口即可完成巡检与恢复。
- **回滚命令**
  - 将新入口标记失效，临时回退到上一个稳定 runbook。

## P1-C 规则漂移防护

- **验证命令**
  - `git diff -- contaboVPS/vpn-service/client-subscription NAS-VPN`
  - 规则快照比对（命名、顺序、默认策略）。
- **通过标准**
  - 规则命名统一、排序一致、默认动作一致。
- **回滚命令**
  - 回切至上一版规则快照。

---

## 3. P2 性能优化批次

## P2-A 协议优先级与吞吐优化（VLESS/HY2/WG）

- **验证命令**
  - `curl -x http://<gateway>:7890 -s https://ifconfig.me`
  - `iperf3`/测速三次取均值（固定时段）
  - 采集延迟、抖动、丢包、下载、上传
- **通过标准**
  - 移动与本地关键场景吞吐提升且抖动下降；协议切换收益可复现。
- **回滚命令**
  - 回退协议优先级到上一稳定排序。

## P2-B MTU/队列参数调优

- **验证命令**
  - 分别测试 MTU 档位（如 1280/1360/1420）并记录吞吐与重传。
  - `ping -M do -s <size> <target>` 验证路径 MTU。
- **通过标准**
  - 无明显分片/重传恶化，综合延迟与吞吐优于基线。
- **回滚命令**
  - 恢复上一版 MTU/队列参数。

---

## 4. 修复前后性能对比模板

| 场景 | 指标 | 修复前 | 修复后 | 变化 |
|---|---|---:|---:|---:|
| 家庭LAN->全球访问 | 下载(Mbps) | - | - | - |
| 家庭LAN->全球访问 | 延迟(ms) | - | - | - |
| iPhone 5G->ExitNode-RPi | 下载(Mbps) | - | - | - |
| iPhone 5G->ExitNode-小主机 | 下载(Mbps) | - | - | - |
| 移动端->NAS WebDAV | 首包延迟(ms) | - | - | - |
| 订阅导入后命中率 | 关键规则命中(%) | - | - | - |

---

## 5. 30分钟巡检与紧急恢复（统一运维骨架）

## 30分钟巡检
1. 5分钟：节点在线与 Exit Node 状态（Tailscale）。  
2. 10分钟：端口与代理链健康（gateway/NAS/VPS）。  
3. 10分钟：关键业务可达（NAS/WebDAV/管理面/外网目标）。  
4. 5分钟：订阅可拉取与规则命中抽样。

## 紧急恢复
1. 先恢复主链路可用（P0 优先）再做优化。  
2. 任一步骤失败立即执行对应回滚命令。  
3. 回滚后必须复测三项：外网可达、家网服务可达、移动端可达。  
4. 记录变更与回滚证据，更新单一事实源文档。

