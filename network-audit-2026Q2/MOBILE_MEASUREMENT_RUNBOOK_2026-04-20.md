# 移动端实测 Runbook（P1-E）

**日期**: 2026-04-20  
**目标**: 在 5G 网络下对四种场景做对比实测，闭环 iPhone ExitNode 根因判断。  
**单一入口**: `network-audit-2026Q2/run_mobile_compare.sh`

---

## 1. 场景矩阵

| scenario | Tailscale | Exit Node |
|---|---|---|
| 5g_direct | 关闭 | — |
| 5g_tailscale_no_exit | 开启 | 不使用 |
| 5g_exit_rpi | 开启 | EpixNAS（树莓派） |
| 5g_exit_minipc | 开启 | backup-gateway（小主机） |

## 2. 测试前准备

1. 确认当前 session：  
   `network-audit-2026Q2/check_mobile_evidence.sh <session>` 返回 PASS。
2. 所有采集脚本已收集完 Segment A/B/C 数据。
3. iPhone 使用固定 SIM、信号格数、楼层位置以减少漂移。
4. 使用统一的 Speedtest 服务端（例如 fixed Ookla server ID），在 CSV 备注列记录 server。

## 3. 采集流程（每个 scenario 做 3 次）

1. 切到目标 scenario，让 Speedtest 稳定 30 秒。
2. 运行 Ookla 测速，记录 download / upload / ping / jitter。
3. 将结果写入  
   `results/<session>/iphone/iphone_speedtest_template.csv`（保持 CSV 顺序）。
4. 每个场景 3 次完成后，切下一个 scenario。

## 4. 对比分析

```
bash network-audit-2026Q2/run_mobile_compare.sh <session>
```

- 输出存档：`network-audit-2026Q2/mobile-compare/<session>/compare_result.json`
- Log：`compare_run.log`
- 关键字段：`bottleneck_hint.value`
  - `likely_access_or_overlay_limit`：5G / Freesky 接入段压制
  - `rpi_node_processing_or_path_weaker`：EpixNAS 处理/出口弱
  - `mini_node_processing_or_path_weaker`：backup-gateway 处理/出口弱
  - `close_performance_check_segment_c_details`：两节点相近，看段 C

## 5. 归档与交付

- 每次实测完成后，在 `P1_EXECUTION_LOG_2026-04-20.md` 追加一行：
  - session ID、hint、主观察、下一步。
- 若出现连续两次 hint 一致，可视为根因稳定，进入 P2 性能治理。
- 若 hint 漂移，优先排查：
  - Tailscale DERP 路径（`tailscale netcheck`）
  - mihomo REDIR/TPROXY 队列（backup-gateway `top`/softirq）
  - VPS 上行（VPS `vnstat` / `iperf3`）

## 6. 回滚

本步骤只生成文件，不改线上配置，无需回滚。如果误写 CSV：

```
git checkout results/<session>/iphone/iphone_speedtest_template.csv
```
