# Three-Tier Maintenance Rhythm & Automation Templates

外部依赖（开源 Skills / MCP）与个人工作记忆的变化频率完全不同。强行共用一个定时周期会导致「记忆更新太滞后」或「上游拉取太频繁」。

参考 **Anthropic Engineering（2026-11）《[The components of agent memory](https://www.anthropic.com/research/components-of-agent-memory)》** 中的 **Offline Consolidation（离线“做梦” / Sleep-time Compute）** 思路，本模板将记忆维护拆分为**快慢分离的三层节奏**：即时捕获显著性 + 每日增量回放原日志 + 每周跨会话巩固与健康体检。

---

## 三层维护节奏总览

| 层级 | 触发频率 | 负责内容 | 写入范围与护栏 |
| :--- | :--- | :--- | :--- |
| **1. 即时沉淀（主力）** | 任务收尾、踩坑纠偏或明确新偏好时 | 手动要求 Agent 更新记忆（或使用客户端学习命令） | 直接更新对应 `memory/topics/*.md` 与 `index.md`；若改长期偏好则同步 `profile.md` + `rules/memory-core.md` 并运行 `sync-all.ps1` |
| **2. 每日增量蒸馏（兜底）** | 每天一次（如 `17:30` 或 `21:00`） | 运行增量采集脚本抽取新增对话（头尾 4000 字 + 原 transcript 路径），提炼可复用技术结论与交接停点并运行 `check-memory-health.ps1` | **仅写** `memory/topics/`、`memory/logs/`、`memory/index.md`；**不自动改**常驻规则、**不自动** `git commit/push` |
| **3. 每周资产维护与“做梦”巩固** | 每周一次（如周一 `09:00`） | 拉取上游 GitHub Skill、同步双端、巡检 Skill；运行 `check-memory-health.ps1`、合并/去重/拆分本周变更的主题页、提出常驻规则晋升候选，安全检查后提交推送 `memory/` 与资产变更 | 仅提交已纳管路径；不自动修改 `rules/memory-core.md`（仅列候选供人工确认）；扫描敏感信息，发现异常立即中止推送 |

---

## 为什么不在每轮对话后立刻自动蒸馏？

- **降噪与显著性筛选**：日常对话包含大量一次性问答、探索草稿和中途推翻的假设，立即写入会迅速污染主题文件。
- **保留原日志真源，防止截取失真**：[`scripts/collect-antigravity-delta.ps1`](../scripts/collect-antigravity-delta.ps1) 采用 4,000 字“65% 头部 + 35% 尾部”截取策略并在会话头附上原始 `transcript.jsonl` 路径；遇到重要技术结论被折叠时，模型可按路径回读原日志核实，避免基于残缺片段总结出错误结论。
- **模型选择建议**：每日增量蒸馏频次低、输入已被脚本裁剪得很小，建议为该任务选用**高推理能力的模型**，以保证降噪判断力、精确技术锚点保真和旧状态覆写的准确性。

---

## 定时任务 Prompt 参考模板（可直接适配到 Antigravity Automations 等调度器）

### 模板 A：每日记忆增量沉淀（示例：每天 17:30）

> 适用权限：允许读写 `<YOUR_ASSETS_REPO>`、运行 `collect-antigravity-delta.ps1`（及 `-AdvanceCursor`）与 `check-memory-health.ps1`、只读访问本地会话日志目录。注意：若客户端终端沙箱限制读取其他会话的日志目录，需允许该采集脚本在沙箱外执行。

```text
在 <YOUR_ASSETS_REPO> 仓库中执行每日记忆增量沉淀任务，按顺序完成并输出简明中文汇总报告：

1. 采集增量对话：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\collect-antigravity-delta.ps1
   若输出 changed_conversations=0，直接执行第 5 步推进游标并汇报「今日无新增需沉淀记忆」。

2. 筛选与增量沉淀（参考 Anthropic《The components of agent memory》原则）：
   - 读取 memory\.delta-inbox.md 与 memory\index.md。
   - 严格过滤：跳过一次性闲聊、纯操作日志、未验证猜测与定时任务自身输出；严禁写入任何密钥、Token、密码或敏感生产数据。
   - 超长消息回查真源：若高价值技术结论在 .delta-inbox.md 中出现 `[middle truncated ...]`，按该会话标题下的 `- Transcript:` 路径与 `step_index` 读取原 `transcript.jsonl` 核实完整细节，禁止基于残缺片段猜测归纳。
   - 锚点保真与结构控制：仅沉淀具备跨会话复用价值的结论（项目阶段/交接停点、已确认根因或纠偏、关键技术边界），原样保留精确类名、方法签名、表字段约束、配置键与 `[Runtime-Verified]`/`[Source-Static]`/`[Unverified]` 边界：
     a) 更新对应 memory\topics\<topic>.md（若单页超过 10 KB 拆分为互链子页；固定可重放操作流程建议沉淀到 `skills/custom/`）；
     b) 必要时在 memory\logs\ 新增 YYYY-MM-DD-<slug>.md（frontmatter 标明 date、source、cwd）；
     c) 同步更新 memory\index.md 的日期与覆盖范围——严守无结论目录原则，不在 index.md 写动态结论。

3. 记忆结构与链接体检：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\check-memory-health.ps1
   若发现断链、孤儿主题页或格式缺失，先修复再推进游标。

4. 安全护栏：
   - 不自动修改 rules/AGENTS.md、rules/memory-core.md 或 memory/profile.md；若发现疑似新的长期偏好，仅在报告中列出待人工确认。
   - 不执行 git commit 或 git push。

5. 推进本地游标：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\collect-antigravity-delta.ps1 -AdvanceCursor

6. 输出汇总报告：
   (1) 扫描与新增对话数；(2) 更新/新增的记忆文件与摘要；(3) check-memory-health.ps1 体检结果；(4) 待确认的疑似新长期偏好；(5) 跳过项或异常提醒。
```

---

### 模板 B：每周资产维护与“做梦”巩固（示例：每周一 09:00）

```text
在 <YOUR_ASSETS_REPO> 仓库中执行每周例行维护任务，按顺序完成并输出简明中文汇总报告：

1. 拉取上游并同步本地 Agent：
   执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\sync-all.ps1 -PullUpstream
   汇总各上游仓库版本、同步状态，以及新增未纳管或已失效的 Skill 清单（仅报告，不擅自修改 upstream.json）。

2. 记忆库周度巩固与体检（Offline Dreaming Consolidation，参考 Anthropic《The components of agent memory》）：
   - 执行：powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\check-memory-health.ps1
   - 检查过去一周变更的 memory/ 文件，合并重复条目、清理已被新结论替代的过时状态（保留未验证边界）；
   - 将超过 10 KB 的 topics/*.md 拆分为互链子页，并核对 index.md 保持无结论目录风格；
   - 若发现跨项目反复出现的纠偏值得上浮为常驻规则，仅在报告中列出「建议晋升到 rules/memory-core.md 的候选条目」供人工确认（不要自动改写 rules/）。
   - 若本步改动了 memory/ 文件，重跑 check-memory-health.ps1 确认 0 errors。

3. 安全检查并提交推送（仅限私有仓库）：
   - 仅关注已纳管路径：rules/、memory/、mcp/、skills/、scripts/、docs/、README.md、.gitignore；跳过编辑器配置、memory/.cursor*.json、memory/.delta-inbox.md 及未纳管文件。
   - 提交前检查 diff，确认无 API Key、Token、密码、.env 或缓存文件；如发现疑似敏感信息立即中止提交与推送并告警。
   - 安全检查通过后提交已纳管变更并推送到 origin main。
```
