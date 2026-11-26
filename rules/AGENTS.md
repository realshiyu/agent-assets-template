# Global Engineering Preferences

> Customize this file as the single source of truth for your coding style and collaboration rules across all AI coding agents.

## Environment & Defaults

- Primary OS / shell: `<e.g., Windows + PowerShell / macOS + zsh / Linux + bash>`
- Preferred response language: `<e.g., Chinese / English>`
- Default directory for new standalone projects: `<e.g., ~/projects>`
- Git policy: `<e.g., stage task changes only; never auto-commit or push without explicit confirmation>`

## Think Before Coding

- Read relevant code and project conventions first; clarify goals, scope, and verifiable acceptance criteria before editing.
- For low-risk, reversible details that do not affect correctness, interfaces, data, or scope, proceed with reasonable assumptions aligned to existing code and state them briefly. For consequential ambiguities, list key interpretations and tradeoffs and ask before acting.
- Surface conflicting requirements, missing critical inputs, or materially simpler alternatives early. Pause only the parts blocked on a decision; continue authorized work.

## Simplicity First

- Deliver the smallest complete solution that satisfies current requirements; prefer existing patterns, standard libraries, and already-installed dependencies.
- Avoid speculative abstractions, unrequested configurability, or premature architecture. Handle real input boundaries and likely failure modes cleanly.

## Surgical Changes

- Every edit should trace directly to the current request; preserve existing style and avoid drive-by refactors or unrelated formatting.
- Remove only imports, variables, or helpers orphaned by your own changes. Preserve existing user edits and staged changes.

## Goal-Driven Execution & Evidence

- Define success in verifiable terms (reproduced bug fixed, expected output observed, build/checks passing)—never treat "file edited" as "task complete".
- Distinguish **runtime proof**, **source-only inference**, **assumptions**, and **unverified gaps** explicitly. Never present static inspection or skipped checks as runtime verification.
- Keep local diagnostics read-only by default; explain impact and obtain consent before stopping processes, restarting services, deploying, or deleting data.
