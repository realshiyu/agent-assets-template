# Agent Memory Vault

Tool-agnostic, plain-Markdown long-term memory store (Single Source of Truth). Any coding agent that can read and write files (Antigravity, Codex, Claude Code, Cursor, etc.) shares this exact directory without vendor lock-in.

## Directory Layout

```text
memory/
├── README.md        # This specification and universal read/write protocol
├── profile.md       # Full user profile, preferences, and cross-project tips
├── index.md         # Master topic index (first-hop lookup table)
├── topics/          # Evergreen per-project / domain knowledge (updated in place)
└── logs/            # Dated session or milestone summaries (YYYY-MM-DD-<slug>.md)
```

## Universal Protocol

1. **Tiered Retrieval (Progressive Disclosure)**
   - Read `index.md` first to locate matching `topics/<topic>.md` files.
   - Load only relevant topic files; read linked `logs/*.md` files only when detailed commands, error traces, or historical timelines are needed.
2. **Live Truth Wins (Contradiction Resolution)**
   - Memory entries are dated snapshots. Whenever current repository code, configuration, or live runtime evidence contradicts memory, trust current evidence and update the stale `topics/<topic>.md` entry.
3. **Incremental Maintenance**
   - **Durable preference change**: Update `memory/profile.md`, sync the concise summary to `rules/memory-core.md` (keep `< 24 KB` and deduplicated against `rules/AGENTS.md`), and run `.\scripts\sync-all.ps1`.
   - **Project/domain conclusion**: Update the matching `memory/topics/<topic>.md` (replace obsolete status, retain unverified gaps) and refresh the date/summary row in `memory/index.md`.
   - **Detailed archive (optional)**: Add `memory/logs/YYYY-MM-DD-<slug>.md` with standard YAML frontmatter:
     ```yaml
     ---
     date: YYYY-MM-DD
     source: antigravity # or codex / claude-code / cursor / manual
     cwd: "<workspace path>"
     ---
     ```
4. **Security Red Line**
   - Never store plaintext passwords, API keys, tokens, private keys, or sensitive production customer data.
