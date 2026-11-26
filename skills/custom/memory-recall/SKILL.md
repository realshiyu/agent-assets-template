---
name: memory-recall
description: Recall or update the user's shared tool-agnostic personal and project memory vault. Use when working on recurring projects listed in the memory index, when the user asks what was decided or done previously, or when saving/updating durable preferences or project conclusions.
---

# Shared Memory Recall & Maintenance

Canonical memory vault (tool-agnostic Markdown SSOT): `<YOUR_ASSETS_REPO>\memory`
> Replace `<YOUR_ASSETS_REPO>` with your actual local repository path before syncing.

## When to Recall

Activate this skill before guessing historical context when:
- The task involves a recurring project or domain tracked in `<YOUR_ASSETS_REPO>\memory\index.md`.
- The user references prior decisions, handoffs, corrections, progress, or asks to check memory.

## Tiered Recall Procedure

1. Read `<YOUR_ASSETS_REPO>\memory\index.md` first to identify matching topic files.
2. Read only the relevant `<YOUR_ASSETS_REPO>\memory\topics\<topic>.md`.
3. Only if detailed commands, symbols, error traces, or timelines are needed, read the linked files in `<YOUR_ASSETS_REPO>\memory\logs\`.
4. **Live truth wins**: Treat memory as dated context. Always verify against current workspace source, config, or live state before asserting facts. If current reality supersedes a memory entry, note the discrepancy and update the memory when appropriate.

## Maintenance & Update Procedure

When the user asks to remember something, corrects a durable preference, or finishes a milestone worth persisting:
1. **Project/domain conclusion**: Update the matching `<YOUR_ASSETS_REPO>\memory\topics\<topic>.md` (replace outdated status, preserve verified boundaries/gaps) and refresh the date/summary in `<YOUR_ASSETS_REPO>\memory\index.md`. Create a new topic file for a new recurring project.
2. **Detailed log (optional)**: Add `<YOUR_ASSETS_REPO>\memory\logs\YYYY-MM-DD-<slug>.md` with standard frontmatter:
   ```yaml
   ---
   date: YYYY-MM-DD
   source: antigravity # or codex / claude-code / cursor / manual
   cwd: "<workspace path>"
   ---
   ```
3. **Durable user preference**: Update `<YOUR_ASSETS_REPO>\memory\profile.md` and sync the concise always-on summary in `<YOUR_ASSETS_REPO>\rules\memory-core.md` (keep it well under 24,000 bytes and deduplicated against `rules\AGENTS.md`), then run `<YOUR_ASSETS_REPO>\scripts\sync-all.ps1` so all local agents stay in sync.
4. **Never store secrets**: Never write passwords, tokens, API keys, private keys, or sensitive production data into the memory vault.
