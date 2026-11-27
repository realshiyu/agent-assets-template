# Architecture & Design Conventions

本文档阐述 `agent-assets-template` 的核心理念、参考 Anthropic 官方记忆工程研究的四层架构映射、多工具适配原则与安全边界。

---

## 1. 核心原则：单一事实源（SSOT）+ 单向投影

不同 AI 编程助手（Antigravity、Codex、Claude Code、Cursor 等）的本地目录结构和插件规范各不相同，但开发者真正需要长期积累的个人资产本质上只有四类。如果直接在各工具的私有目录里分别维护，很快就会出现规则漂移、技能失联和记忆孤岛。

本模板采用 **SSOT + Thin Adapter（单一事实源 + 薄适配层）** 模式：
- **唯一编辑点**：所有声明式资产只在你的私有资产仓库中修改。
- **单向投影**：通过 `scripts/sync-*.ps1` 将规则、技能和 MCP 清单投影到各个本地 Agent。
- **数据不重复拷贝**：体积较大的 `memory/` 记忆库保留在仓库单一目录中，各 Agent 仅通过轻量的 `memory-recall` Skill 按路径按需读取与写回，避免多端各自拷贝导致记忆分叉。

---

## 2. 四类声明式资产的分层边界

| 资产类型 | 仓库位置 | 开放标准 / 格式 | 跨 Agent 要点 |
| :--- | :--- | :--- | :--- |
| **全局规则** | `rules/AGENTS.md`<br>`rules/memory-core.md` | Plain Markdown | 写通用行为规范与工程偏好；不写死特定客户端专属工具名；常驻记忆规则严格控制在 **24 KB / 200 行以内** |
| **长期记忆** | `memory/` | Plain Markdown + YAML Frontmatter | 按「常驻精简核心 -> 无结论索引 -> 互链主题页 -> 日志与原会话真源」分层；不分工具子目录，仅在日志元数据用 `source` 标注来源 |
| **技能（Skills）** | `skills/custom/`<br>`skills/upstream.json` | `SKILL.md` 规范 | **自建技能**直接进源码（存放固定可重放的多步骤流程）；**第三方开源技能**只登记上游 GitHub 仓库与所需 skill 列表，由脚本拉取并物理分发 |
| **外部工具（MCP）** | `mcp/servers.json` | Standard MCP JSON | 只存 `command`/`args`/`url`；密钥一律使用 `${ENV_VAR}` 占位符，绝不落明文 |

### 明确不纳入版本控制的内容
- 登录凭据与令牌（如 `auth.json`、OAuth token、API key）
- 原始全量会话历史与客户端私有数据库（`.pb`、SQLite、WAL/SHM 缓存）
- 各客户端内置运行时插件或权限审批记录
- 每日增量蒸馏的本地游标与收件箱（`memory/.cursor*.json`、`memory/.delta-inbox.md`）

---

## 3. 记忆架构设计：对 Anthropic《The components of agent memory》的工程落地

本模板的记忆设计直接借鉴 **Anthropic Engineering（2026-11）发布的《[The components of agent memory](https://www.anthropic.com/research/components-of-agent-memory)》** 与 **Claude Code 分层记忆实践**：

| Anthropic 四层模型 | 本模板对应文件 | 工程约束与设计意图 |
| :--- | :--- | :--- |
| **1. Injected Context（预加载顶层）** | `rules/memory-core.md` + `memory/index.md` | 顶层常驻规则严格保持在 `24 KB` / `200` 行以内，避免指令随长度衰减，也防止错误规则毒化后续所有会话 |
| **2. Structured Representations（互链 Wiki）** | `memory/topics/*.md` | 单页控制 `<= 10 KB`；跨主题用相对 Markdown 链接互链，既保留跨文档推理增益，又防止单页长成“博尔赫斯帝国地图” |
| **3. Memory Notes（过程笔记）** | `memory/logs/YYYY-MM-DD-*.md` | 仅按需下钻读取，保留日期、来源与工作目录 frontmatter 及详细排查轨迹 |
| **4. Raw Transcripts & Ground Truth（真源）** | 本地会话 `transcript.jsonl` + 当前仓库源码 | 增量采集时附带原 transcript 路径；记忆与源码/运行现场冲突时，**始终以当前真实证据为准** |

### 五条关键实证护栏
1. **无结论目录原则（Conclusion-Free Index）**：`memory/index.md` 只描述各 `topics/*.md` 的覆盖范围与检索词，不写动态结论。避免目录里一句过时或半截的摘要直接误导新会话，迫使检索时完整阅读对应主题页的边界与前置条件。
2. **高显著性（Salience）筛选**：只沉淀跨会话需要复用、且无法直接从当前工作区代码一眼读出的结论（架构陷阱、纠偏规则、未验证边界、交接停点），不流水账式记录易变过程状态。
3. **关键技术锚点原文照录**：Anthropic 的多文档评测显示，抽象改写容易丢失关键约束。记录工程结论时须原样保留精确类名、方法签名、SQL/表字段约束、配置键以及 `[Runtime-Verified]` / `[Source-Static]` / `[Unverified]` 验证口径。
4. **知识与流程分流**：领域事实、踩坑边界留在 `memory/topics/`；一旦某个多步任务固化为可重复执行的标准操作规程，应提炼为 `skills/custom/<skill>/SKILL.md`，避免主题记忆被操作手册撑大。
5. **离线“做梦（Dreaming）”+ 确定性体检**：不靠人工或模型肉眼查断链，改由 [`scripts/check-memory-health.ps1`](../scripts/check-memory-health.ps1) 确定性算出规则体积水位、索引与主题页双向断链、孤儿页及缺失 frontmatter，再由每周维护任务集中修补与合并。

---

## 4. 平台适配中的工程实践细节

- **Windows 编码兼容**：Windows PowerShell 5.1 默认 `Set-Content -Encoding UTF8` 会写入 BOM，容易导致部分 JSON/YAML 解析器失败；本模板所有脚本统一使用 `.NET UTF8Encoding($false)` 读写 **无 BOM UTF-8**。
- **物理拷贝优于目录联接（Junction）**：部分 Agent 的插件发现器不会遍历 Windows 目录联接（reparse points）。因此第三方上游仓库克隆在独立的 `repos/` 目录保持纯净 Git 状态，再通过同步脚本物理拷贝所需 skill 目录到目标客户端。
- **非破坏性配置检查**：像 Codex 的 `~/.codex/config.toml` 包含大量运行时与桌面端字段，同步脚本绝不暴力覆盖 `config.toml`，仅检查缺失的 MCP 并打印配置片段供人工合并。
- **扩展新 Agent 的方法**：若未来新增 Claude Code、Cursor 或其他工具，只需在 `scripts/` 新增一个 `sync-<agent>.ps1`（将 `rules/`、`skills/`、`mcp/` 映射到该工具的约定路径），并在 `scripts/sync-all.ps1` 中接入即可，核心资产零改动。
