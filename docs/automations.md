# Three-Tier Maintenance Rhythm & Automation Templates

外部依赖（开源 Skills / MCP）与个人工作记忆的变化频率完全不同。强行共用一个定时周期会导致「记忆更新太滞后」或「上游拉取太频繁」。本模板推荐**快慢分离的三层维护节奏**。

---

## 三层维护节奏总览

| 层级 | 触发频率 | 负责内容 | 写入范围与护栏 |
| :--- | :--- | :--- | :--- |
| **1. 即时沉淀（主力）** | 任务收尾、踩坑纠偏或明确新偏好时 | 手动要求 Agent 更新记忆（或使用客户端学习命令） | 直接更新对应 `memory/topics/*.md` 与 `index.md`；若改长期偏好则同步 `profile.md` + `rules/memory-core.md` 并运行 `sync-all.ps1` |
| **2. 每日增量蒸馏（兜底）** | 每天一次（如 `17:30` 或 `21:00`） | 运行增量采集脚本，仅抽取上次游标之后的新增对话，提炼可复用技术结论与交接停点 | **仅写** `memory/topics/`、`memory/logs/`、`memory/index.md`；**不自动改**常驻规则、**不自动** `git commit/push` |
| **3. 每周资产维护与瘦身** | 每周一次（如周一 `09:00`） | 拉取上游 GitHub Skill、同步双端 Agent、巡检新增/失效 Skill、对 `memory/topics/` 去重瘦身、安全检查后提交推送 | 仅提交已纳管路径；扫描敏感信息，发现异常立即中止推送 |

---

## 为什么不在每轮对话后立刻自动蒸馏？

- **降噪**：日常对话包含大量一次性问答、探索草稿和中途推翻的假设，立即写入会迅速污染主题文件。
- **控制成本**：每天仅在固定时间跑一次增量抽取（先由本地脚本剥离庞大工具日志，只保留精简对话文本），无新增对话直接跳过，token 开销极低且归纳质量可控。
- **模型选择建议**：每日增量蒸馏频次低、输入已被脚本裁剪得很小，建议为该任务选用**高推理能力的模型**，以保证降噪判断力、证据边界保留和旧状态覆写的准确性。

---

## 定时任务 Prompt 参考模板（可直接适配到 Antigravity Automations 等调度器）

### 模板 A：每日记忆增量沉淀（示例：每天 17:30）

> 适用权限：允许读写 `<YOUR_ASSETS_REPO>`、运行 `collect-antigravity-delta.ps1`（及 `-AdvanceCursor`）、只读访问本地会话日志目录。注意：若客户端终端沙箱限制读取其他会话的日志目录，需允许该采集脚本在沙箱外执行。

```text
在 <YOUR_ASSETS_REPO> 仓库中执行每日记忆增量沉淀任务，按顺序完成并输出简明中文汇总报告：

1. 采集增量对话：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\collect-antigravity-delta.ps1
   若输出 changed_conversations=0，直接执行第 4 步推进游标并汇报「今日无新增需沉淀记忆」。

2. 筛选与增量沉淀：
   - 读取 memory\.delta-inbox.md 与 memory\index.md。
   - 严格过滤：跳过一次性闲聊、纯操作日志、未验证猜测与定时任务自身输出；严禁写入任何密钥、Token、密码或敏感生产数据。
   - 仅将具备跨会话复用价值的结论（项目进展/交接停点、已确认根因或纠偏、关键技术边界）更新到对应 memory\topics\<topic>.md 与 memory\index.md；必要时在 memory\logs\ 新增 YYYY-MM-DD-<slug>.md（frontmatter 标明 date、source、cwd）。

3. 安全护栏：
   - 不自动修改 rules/AGENTS.md、rules/memory-core.md 或 memory/profile.md；若发现疑似新的长期偏好，仅在报告中列出待人工确认。
   - 不执行 git commit 或 git push。

4. 推进本地游标：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\collect-antigravity-delta.ps1 -AdvanceCursor

5. 输出汇总报告：
   (1) 扫描与新增对话数；(2) 更新/新增的记忆文件与摘要；(3) 待确认的疑似新长期偏好；(4) 跳过项或异常提醒。
```

---

### 模板 B：每周资产维护与同步（示例：每周一 09:00）

```text
在 <YOUR_ASSETS_REPO> 仓库中执行每周例行维护任务，按顺序完成并输出简明中文汇总报告：

1. 拉取上游并同步本地 Agent：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\sync-all.ps1 -PullUpstream
   汇总各上游仓库版本、同步状态，以及新增未纳管或已失效的 Skill 清单（仅报告，不擅自修改 upstream.json）。

2. 记忆周度轻度整理（可选）：
   检查 memory/topics/ 下本周更新的文件，合并重复条目、清理已被新结论替代的过时状态，确认 rules/memory-core.md 体积远小于 24 KB。

3. 安全检查并提交推送（仅限私有仓库）：
   - 仅关注已纳管路径：rules/、memory/、mcp/、skills/、scripts/、docs/、README.md、.gitignore；跳过编辑器配置及未纳管文件。
   - 提交前检查 diff，确认无 API Key、Token、密码、.env 或缓存文件；如发现疑似敏感信息立即中止提交与推送并告警。
   - 安全检查通过后提交已纳管变更并推送到 origin main。
```
