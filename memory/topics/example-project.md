# Example Service (`<path/to/example-service>`)

- **Repository**: `<path/to/example-service>`
- **Last updated**: 2026-01-01

## 1. Architecture & Key Anchors
- Entry point: `src/server/index.ts` (HTTP API + worker pool).
- Configuration precedence: environment variables > `config/local.yaml` > defaults.

## 2. Confirmed Decisions & Corrections
- **2026-01-01 Cache TTL correction**: `session` cache uses sliding expiration only on write, not on read; stale reads after idle timeout are expected until re-authentication.

## 3. Unverified Gaps / Open Acceptance Items
- Load testing under >500 concurrent connections has not yet been executed in staging; do not assume current connection pool defaults are sufficient for peak traffic.

## Related Logs
- [2026-01-01 Example investigation & handoff](../logs/2026-01-01-example-session.md)
