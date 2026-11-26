# agent-assets-template

> **Single Source of Truth (SSOT) template for personal AI coding agent assets.**  
> Decouple your **rules, long-term memory, custom skills, upstream skill registries, and MCP configs** from vendor-specific directories so you can work across **Antigravity, Codex, Claude Code, Cursor**, or switch model providers with zero lock-in.

[中文说明](#中文说明) | [Architecture Spec](docs/architecture.md) | [Maintenance & Automations](docs/automations.md)

---

## Why a Template Repository (Not a Single-Vendor Plugin)?

- **Vendor-specific plugins** lock your workflow to one tool and contradict cross-agent portability.
- **Standalone skills** only carry instructions—they cannot version-control your rules, MCP registry, upstream skill list, memory vault, and multi-agent sync scripts together.
- **A Git Template Repository** is the right abstraction: click **Use this template** on GitHub to create your own **private** repository, edit assets in one place, and project them to every coding agent you use.

---

## Core Philosophy

1. **Declarative Assets Only (SSOT)**  
   Version-control only portable, declarative assets (`rules/`, `memory/`, `mcp/`, `skills/`). Never commit login tokens, API keys, raw chat histories, SQLite caches, or vendor runtime plugins.
2. **Tool-Agnostic Tiered Memory (Plain Markdown)**  
   Store long-term knowledge in plain Markdown—not in proprietary databases—organized in 3 layers (`profile.md` -> `index.md` -> `topics/` & `logs/`), loaded on demand (**Progressive Disclosure**), with **live repository truth always overriding stale memory**.
3. **Separate Cadences for Fast vs. Slow Assets**  
   - **Real-time**: Record high-value conclusions or preference corrections immediately after finishing a task.
   - **Daily (incremental)**: Distill only new conversation deltas via a local cursor (no auto-rewriting core rules, no auto-push).
   - **Weekly**: Pull upstream GitHub skill repositories, sync all local agents, audit new/deprecated skills, and tidy/deduplicate `memory/topics/`.

```mermaid
flowchart LR
    SSOT["Your Private Repo\n(agent-assets SSOT)\nrules / memory / mcp / skills"]
    Sync["scripts/sync-all.ps1\n(One-way Projection)"]
    AG["Antigravity\n~/.gemini/config/plugins/"]
    CX["Codex\n~/.codex/"]
    Other["Claude Code / Cursor / Future Agents\n(Thin Adapter)"]

    SSOT --> Sync
    Sync --> AG
    Sync --> CX
    Sync -.-> Other
    AG <-->|"On-demand recall & write-back\n(memory-recall skill)"| SSOT
    CX <-->|"On-demand recall & write-back\n(memory-recall skill)"| SSOT
```

---

## Repository Layout

```text
agent-assets-template/
├── README.md                              # Overview & quick start
├── docs/
│   ├── architecture.md                    # Design principles, asset taxonomy & privacy boundaries
│   └── automations.md                     # Three-tier maintenance rhythm & prompt templates
├── rules/
│   ├── AGENTS.md                          # Global engineering & collaboration rules (SSOT)
│   └── memory-core.md                     # Concise always-on personal memory core (keep < 24 KB)
├── memory/                                # Tool-agnostic Markdown memory vault
│   ├── README.md                          # Universal recall & write-back protocol
│   ├── profile.md                         # Full user profile & durable preferences
│   ├── index.md                           # Master topic index (first-hop lookup)
│   ├── topics/
│   │   └── example-project.md             # Per-project / domain evergreen knowledge template
│   └── logs/
│       └── 2026-01-01-example-session.md  # Dated milestone/session archive template
├── mcp/
│   ├── servers.json                       # Active MCP registry (starts empty; copy from example)
│   └── servers.example.json               # Example MCP config using ${ENV_VAR} placeholders
├── skills/
│   ├── custom/
│   │   └── memory-recall/
│   │       └── SKILL.md                   # Portable skill for tiered memory recall & updates
│   ├── upstream.json                      # Active upstream GitHub skill list (starts empty)
│   └── upstream.example.json              # Example upstream repository manifest
└── scripts/
    ├── sync-all.ps1                       # Unified entry: -Target All|Antigravity|Codex, -PullUpstream, -DryRun
    ├── sync-antigravity.ps1               # Syncs rules, MCP, custom & upstream skills to Antigravity
    ├── sync-codex.ps1                     # Syncs AGENTS.md & skills to Codex (non-destructive config check)
    └── collect-antigravity-delta.ps1      # Cursor-based incremental conversation collector for daily memory
```

---

## Quick Start (Windows + PowerShell)

> **Privacy First**: Always create your personal instance as a **Private** GitHub repository—never push personal memory, internal project names, or local paths to a public repo.

1. **Create your private repository** from this template and clone it locally (e.g. `~/my-agent-assets`).
2. **Customize your assets**:
   - Edit `rules/AGENTS.md` and `rules/memory-core.md` (replace `<YOUR_ASSETS_REPO>` with your actual local repo path).
   - Update `skills/custom/memory-recall/SKILL.md` with your actual `<YOUR_ASSETS_REPO>/memory` path.
   - Populate `memory/profile.md`, `memory/index.md`, and add real files under `memory/topics/`.
   - Optionally copy entries from `mcp/servers.example.json` -> `mcp/servers.json` and `skills/upstream.example.json` -> `skills/upstream.json`.
3. **Preview sync (dry run, makes no changes)**:
   ```powershell
   .\scripts\sync-all.ps1 -DryRun
   ```
4. **Sync to local agents**:
   ```powershell
   # Sync local assets only
   .\scripts\sync-all.ps1

   # Pull latest upstream GitHub skills and sync both Antigravity & Codex
   .\scripts\sync-all.ps1 -PullUpstream

   # Sync a single target agent
   .\scripts\sync-all.ps1 -Target Antigravity
   .\scripts\sync-all.ps1 -Target Codex
   ```
5. **(Optional) Configure Automations**: Follow [docs/automations.md](docs/automations.md) to set up daily incremental memory distillation and weekly asset maintenance.

---

## 中文说明

本项目是一个**跨 AI 编程助手的个人资产单一事实源（SSOT）模板仓库**，用于将你的全局规则、长期记忆、自建技能、上游开源技能清单和 MCP 配置从各个工具的私有目录中解耦，实现在 **Antigravity、Codex、Claude Code、Cursor** 及不同模型供应商之间的低成本迁移与互通。

### 核心设计要点
- **为什么是模板仓库而不是某一家插件**：插件会绑定单一客户端；模板仓库让你一键生成自己的**私有仓库**，以开放标准（`AGENTS.md`、`SKILL.md`、纯 Markdown 记忆、通用 MCP JSON）作为唯一真相源，再通过薄同步脚本分发给各客户端。
- **三层通用记忆库（`memory/`）**：按 `profile.md`（常驻画像）→ `index.md`（主题索引）→ `topics/*.md`（按项目持续演进）与 `logs/*.md`（按日期留档）分层，按需渐进加载以节省上下文，并强制「当前仓库源码/现场证据高于历史记忆」。
- **快慢分离的三层维护节奏**：高价值结论任务结束时即时记；每日一次游标增量蒸馏兜底（不改常驻规则、不自动推送）；每周一次拉取上游开源技能、同步双端并整理记忆去重。详见 [docs/architecture.md](docs/architecture.md) 与 [docs/automations.md](docs/automations.md)。

### 隐私与安全红线
- 请务必基于本模板创建 **Private（私有）** 仓库存放你的真实配置与记忆。
- 严禁向仓库提交 API Key、Token、密码、登录态、原始聊天全量记录或敏感生产数据；MCP 密钥一律使用 `${ENV_VAR}` 占位符。
- 本地增量游标与临时收件箱（`memory/.cursor*.json`、`memory/.delta-inbox.md`）已默认写入 `.gitignore`。
