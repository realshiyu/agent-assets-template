# Example Service (`<path/to/example-service>`)

- **Related Topics**: *(Add relative links when splitting a large domain, e.g. `[Example Infra](example-infra.md)`)*
- **Repository**: `<path/to/example-service>`
- **Last updated**: 2026-01-01

## 1. Architecture & Key Anchors
- Entry point: `src/server/index.ts` (HTTP API + worker pool).
- Configuration precedence: environment variables > `config/local.yaml` > defaults.

## 2. Confirmed Decisions & Corrections
- **2026-01-01 Cache TTL correction `[Source-Static]`**: `src/cache/sessionStore.ts` refreshes `SESSION_TTL_SECONDS` (`1800`) only on `set()`, not on `get()`; stale reads after idle timeout are expected until re-authentication.

## 3. Unverified Gaps / Open Acceptance Items
- `[Unverified]` Load testing under >500 concurrent connections and staging Redis `maxmemory-policy` have not yet been inspected live; do not assume current connection pool defaults are sufficient for peak traffic.

## Related Logs
- [2026-01-01 Example investigation & handoff](../logs/2026-01-01-example-session.md)
