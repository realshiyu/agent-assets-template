# Architecture & Design Conventions

本文档阐述 `agent-assets-template` 的核心理念、资产分层标准、多工具适配原则与安全边界。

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
| **全局规则** | `rules/AGENTS.md`<br>`rules/memory-core.md` | Plain Markdown | 写通用行为规范与工程偏好；不写死特定客户端专属工具名；常驻记忆规则严格控制在 **24 KB 以内** |
| **长期记忆** | `memory/` | Plain Markdown + YAML Frontmatter | 按「画像 -> 索引 -> 主题 -> 日志」分层；不分工具子目录，仅在日志元数据用 `source` 标注来源 |
| **技能（Skills）** | `skills/custom/`<br>`skills/upstream.json` | `SKILL.md` 规范 | **自建技能**直接进源码；**第三方开源技能**只登记上游 GitHub 仓库与所需 skill 列表，由脚本拉取并物理分发 |
| **外部工具（MCP）** | `mcp/servers.json` | Standard MCP JSON | 只存 `command`/`args`/`url`；密钥一律使用 `${ENV_VAR}` 占位符，绝不落明文 |

### 明确不纳入版本控制的内容
- 登录凭据与令牌（如 `auth.json`、OAuth token、API key）
- 原始全量会话历史与客户端私有数据库（`.pb`、SQLite、WAL/SHM 缓存）
- 各客户端内置运行时插件或权限审批记录
- 每日增量蒸馏的本地游标与收件箱（`memory/.cursor*.json`、`memory/.delta-inbox.md`）

---

## 3. 为什么采用「纯 Markdown 三层记忆」而非私有数据库

1. **零厂商锁定**：任何支持文件读写的 Agent、IDE 甚至 Obsidian 都可以直接浏览、检索和编辑。
2. **上下文预算可控（Progressive Disclosure）**：
   - **第 1 层（Always-On）**：`rules/memory-core.md` 仅放高密度个人偏好与跨项目原则（建议 3–6 KB），每轮自动生效。
   - **第 2 层（Index + Topic）**：命中相关项目或回顾历史时，先读 `memory/index.md`，再只加载对应的 `memory/topics/<topic>.md`。
   - **第 3 层（Detailed Logs）**：仅在需要排查命令、具体符号或时间线时，才按链接下钻 `memory/logs/YYYY-MM-DD-<slug>.md`。
3. **冲突裁决规则（Contradiction Resolution）**：记忆只是带日期的历史上下文。当当前代码库源码、配置文件或运行现场与旧记忆冲突时，**始终以当前真实证据为准**，并同步修订过期的 `topics/*.md`。
4. **可扩展性**：当前期条目在数十至数百篇时，零依赖纯索引最轻最稳；未来若增长到数千篇，可在不改变 Markdown 文件的前提下，在 `memory/` 上层挂载本地只读检索工具（如 BM25 / 本地检索 MCP）。

---

## 4. 平台适配中的工程实践细节

- **Windows 编码兼容**：Windows PowerShell 5.1 默认 `Set-Content -Encoding UTF8` 会写入 BOM，容易导致部分 JSON/YAML 解析器失败；本模板所有脚本统一使用 `.NET UTF8Encoding($false)` 读写 **无 BOM UTF-8**。
- **物理拷贝优于目录联接（Junction）**：部分 Agent 的插件发现器不会遍历 Windows 目录联接（reparse points）。因此第三方上游仓库克隆在独立的 `repos/` 目录保持纯净 Git 状态，再通过同步脚本物理拷贝所需 skill 目录到目标客户端。
- **非破坏性配置检查**：像 Codex 的 `~/.codex/config.toml` 包含大量运行时与桌面端字段，同步脚本绝不暴力覆盖 `config.toml`，仅检查缺失的 MCP 并打印配置片段供人工合并。
- **扩展新 Agent 的方法**：若未来新增 Claude Code、Cursor 或其他工具，只需在 `scripts/` 新增一个 `sync-<agent>.ps1`（将 `rules/`、`skills/`、`mcp/` 映射到该工具的约定路径），并在 `scripts/sync-all.ps1` 中接入即可，核心资产零改动。
