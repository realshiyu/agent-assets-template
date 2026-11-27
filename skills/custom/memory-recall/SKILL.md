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

1. Read `<YOUR_ASSETS_REPO>\memory\index.md` first to identify matching topic files (`index.md` lists scope & keywords only; never rely on it for conclusions).
2. Read only the relevant `<YOUR_ASSETS_REPO>\memory\topics\<topic>.md` (and follow sibling links only when a task spans subdomains).
3. Only if detailed commands, symbols, error traces, or timelines are needed, read the linked files in `<YOUR_ASSETS_REPO>\memory\logs\`.
4. **Live truth wins**: Treat memory as dated context. Always verify against current workspace source, config, or live state before asserting facts. If current reality supersedes a memory entry, note the discrepancy and update the memory when appropriate.

## Maintenance & Update Procedure

When the user asks to remember something, corrects a durable preference, or finishes a milestone worth persisting:
1. **Project/domain conclusion**: Update the matching `<YOUR_ASSETS_REPO>\memory\topics\<topic>.md` (replace outdated status, preserve verbatim symbol/SQL/config anchors and verification status `[Runtime-Verified]` / `[Source-Static]` / `[Unverified]`), and refresh the date/scope in `<YOUR_ASSETS_REPO>\memory\index.md` without adding dynamic conclusions to the index.
   - Keep each `topics/*.md` bounded (`<= 10 KB`): if a topic grows past 10 KB, split it into cross-linked subdomain pages and register all of them in `index.md`.
   - Keep repeatable multi-step workflows in `skills/custom/` rather than bloating `memory/topics/`.
2. **Detailed log (optional)**: Add `<YOUR_ASSETS_REPO>\memory\logs\YYYY-MM-DD-<slug>.md` with standard frontmatter:
   ```yaml
   ---
   date: YYYY-MM-DD
   source: antigravity # or codex / claude-code / cursor / manual
   cwd: "<workspace path>"
   ---
   ```
3. **Health check**: After editing `memory/`, run `powershell -ExecutionPolicy Bypass -File <YOUR_ASSETS_REPO>\scripts\check-memory-health.ps1` to verify zero broken links, zero orphan topics, and valid budgets/frontmatter.
4. **Durable user preference**: Update `<YOUR_ASSETS_REPO>\memory\profile.md` and sync the concise always-on summary in `<YOUR_ASSETS_REPO>\rules\memory-core.md` (keep it well under 24,000 bytes / 200 lines and deduplicated against `rules\AGENTS.md`), then run `<YOUR_ASSETS_REPO>\scripts\sync-all.ps1` so all local agents stay in sync.
5. **Never store secrets**: Never write passwords, tokens, API keys, private keys, or sensitive production data into the memory vault.
