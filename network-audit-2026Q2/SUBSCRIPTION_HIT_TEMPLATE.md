# 订阅命中观测模板（P1-S）

**目的**: 为每次订阅发布建立“规则 → 命中证据”的可审计对照，取代肉眼拍照 / 截屏。  
**发布源**: 以 `SUBSCRIPTION_RELEASE_MANIFEST_2026-04-20.md` 中的 Canonical 文件 + SHA-256 为准。

---

## 1. 采集步骤

### 1.1 Mac / PC（Clash Verge / Mihomo Party）

1. 订阅链接导入 Canonical 文件，确认客户端显示的 SHA 与发布清单一致。  
2. 打开「连接/Logs」，清空日志。  
3. 依次访问以下 URL：
   - `https://chat.openai.com`  → 期望命中分组 `AI`
   - `https://claude.ai`         → 期望命中分组 `AI`
   - `https://web.telegram.org`  → 期望命中分组 `Telegram`
   - `https://twitter.com`       → 期望命中分组 `Social`
   - `https://github.com`        → 期望命中分组 `Dev` 或 `Node Selection`
   - `https://baidu.com`         → 期望命中分组 `DIRECT` / `GEOIP,CN`
4. 导出日志，保存为：  
   `network-audit-2026Q2/subscription-hits/<yyyymmdd>/<host>_clash_hit.log`

### 1.2 iPhone / iPad（Shadowrocket / Clash Meta）

1. 以 Canonical 订阅链接刷新配置，确认更新时间。  
2. 使用移动数据（5G，关闭 Wi-Fi），依次访问上述 URL。  
3. 在客户端「最近活动 / 连接」内截图每条命中的规则与节点：  
   - 保存到 `network-audit-2026Q2/subscription-hits/<yyyymmdd>/iphone_hit_*.png`

### 1.3 上报 CSV

用以下表头登记到  
`network-audit-2026Q2/subscription-hits/<yyyymmdd>/hits.csv`：

```
timestamp,client,url,matched_rule,selected_group,selected_node,latency_ms
```

## 2. 验收标准

| 域名 | 期望分组 | 期望结果 |
|---|---|---|
| chat.openai.com | AI | 命中 `DOMAIN-SUFFIX,openai.com` 或 `ai` RULE-SET |
| claude.ai | AI | 命中 `DOMAIN-SUFFIX,anthropic.com` / `claude.ai` |
| web.telegram.org | Telegram | 命中 `telegram` RULE-SET |
| twitter.com | Social | 命中 `twitter` RULE-SET |
| github.com | Dev / Node Selection | 命中 `DOMAIN-SUFFIX,github.com` |
| baidu.com | DIRECT | 命中 `GEOIP,CN` 或 `MATCH` 的兜底分流 |

如果任一 URL 未命中期望分组，需要立即记录：
1. 实际命中的规则；  
2. 实际选择的节点；  
3. 客户端版本与配置哈希；  
4. 回滚到上一个发布哈希的时间点。

## 3. 归档与回滚

- 每个验收日建立一个日期目录；  
- 验证 PASS 后在 `P1_EXECUTION_LOG_2026-04-20.md` 中追加一行“订阅命中验收已完成 + 指向目录”；  
- 未 PASS 时按发布清单回滚到上一哈希版本，并在日志中记录回滚原因。
