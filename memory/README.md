# Agent Memory Vault

Tool-agnostic, plain-Markdown long-term memory store (Single Source of Truth). Any coding agent that can read and write files (Antigravity, Codex, Claude Code, Cursor, etc.) shares this exact directory without vendor lock-in.

> **Architectural Inspiration**: This vault adapts the layered memory design from **Anthropic Engineering's *[The components of agent memory](https://www.anthropic.com/research/components-of-agent-memory)* (Nov 2026)** and **Claude Code's tiered memory model**, combining a compact always-loaded core, a conclusion-free routing index, bounded cross-linked topic pages, raw transcript ground truth, and scheduled offline "Dreaming" consolidation.

## Directory Layout

```text
memory/
├── README.md        # This specification and universal read/write protocol
├── profile.md       # Full user profile, preferences, and cross-project tips
├── index.md         # Conclusion-free master topic index (first-hop lookup table)
├── topics/          # Bounded, cross-linked per-project / subdomain knowledge (<= 10 KB per page)
└── logs/            # Dated session or milestone summaries (YYYY-MM-DD-<slug>.md)
```

## Universal Protocol

1. **Tiered Retrieval (Progressive Disclosure)**
   - Read `index.md` first to locate matching `topics/<topic>.md` files. Keep `index.md` **conclusion-free** (scope and keywords only) so readers inspect the actual topic file with its preconditions and unverified gaps.
   - Load only relevant topic files (and follow sibling links only when spanning subdomains); read linked `logs/*.md` files only when detailed commands, error traces, or historical timelines are needed.
2. **Live Truth Wins (Contradiction Resolution)**
   - Memory entries are dated snapshots. Whenever current repository code, configuration, or live runtime evidence contradicts memory, trust current evidence and update the stale `topics/<topic>.md` entry.
3. **Topic Size Bounds, Verbatim Anchors & Procedure Separation**
   - **Size cap**: Keep each `topics/*.md` bounded (`<= 10 KB`). When a topic grows larger, split it into cross-linked subdomain pages and register all of them in `index.md`.
   - **Verbatim anchors**: Preserve exact class/method names, SQL/schema constraints, config keys, commit hashes, and `[Runtime-Verified]` / `[Source-Static]` / `[Unverified]` boundaries—never paraphrase them away.
   - **Knowledge vs. procedures**: Store domain facts and traps in `memory/topics/`; extract repeatable multi-step workflows into `skills/custom/<skill>/SKILL.md`.
4. **Incremental Maintenance & Health Checks**
   - **Durable preference change**: Update `memory/profile.md`, sync the concise summary to `rules/memory-core.md` (keep `< 24 KB` / `< 200` lines and deduplicated against `rules/AGENTS.md`), and run `.\scripts\sync-all.ps1`.
   - **Project/domain conclusion**: Update the matching `memory/topics/<topic>.md` (replace obsolete status, retain unverified gaps) and refresh the date/scope row in `memory/index.md`.
   - **Detailed archive (optional)**: Add `memory/logs/YYYY-MM-DD-<slug>.md` with standard YAML frontmatter:
     ```yaml
     ---
     date: YYYY-MM-DD
     source: antigravity # or codex / claude-code / cursor / manual
     cwd: "<workspace path>"
     ---
     ```
   - **Health audit**: After editing `memory/`, run `.\scripts\check-memory-health.ps1 -FailOnError` to verify budgets, bidirectional index/topic links, and log frontmatter.
5. **Security Red Line**
   - Never store plaintext passwords, API keys, tokens, private keys, or sensitive production customer data.
