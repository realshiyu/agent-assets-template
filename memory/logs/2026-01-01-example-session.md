---
date: 2026-01-01
source: manual
cwd: "<path/to/example-service>"
---

# Example Session Summary: Cache TTL Investigation

## Context
Investigated why idle sessions expired earlier than expected in `example-service`.

## Confirmed Findings (Source-Verified)
- `src/cache/sessionStore.ts` refreshes TTL only on `set()`, not on `get()`.
- Default TTL is controlled by `SESSION_TTL_SECONDS` (default `1800`).

## Unverified Gaps
- Staging Redis cluster eviction policy (`maxmemory-policy`) was not inspected live.
