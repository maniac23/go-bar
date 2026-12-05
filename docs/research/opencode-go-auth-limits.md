# OpenCode Go: auth, key scopes, rate limits, caching, errors

Research for GitHub issue #4. Plain-language summary; each claim links to its source. Sources were checked on 2026-12-04.

## Short answer

- Go uses a normal OpenCode Console API key sent as `Authorization: Bearer <key>`. There is no separate Go auth flow for API calls.
- Keys can be **Restricted** to specific resources, or set to **Read only**. A key limited to **Usage › Read** can read the Console usage export. The Go usage meter's required permission is not documented (see ASSUMPTIONS).
- Go's usage meter is `GET /inference/go/v1/usage` (three windows: 5-hour `rolling`, `weekly`, `monthly`), returning percent and reset time. No documented rate-limit headers or caching headers exist for it.
- Errors are JSON with a `type` field. Documented: `401` (bad/revoked key), `403` (no Go subscription, or key lacks permission), `429` with `GoUsageLimitError` when a Go window is exhausted (`Retry-After` seen in OpenCode's client code), `503` only documented for the usage export.
- Outages: no status code is documented for general Go outages; the observed multi-hour `429` incidents are community reports.

## VERIFIED

### Authentication

- Keys are sent as `Authorization: Bearer oc_sk_...`. Source: [Console API overview](https://opencode.ai/docs/console/api) and [Inference API](https://opencode.ai/docs/console/api/inference).
- Go usage endpoint accepts a **personal API key** (subscriber) or a **service account key**; on Go Teams, any member's personal key. Source: [Go docs, Usage](https://opencode.ai/docs/console/go#usage-limits).
- Each key works in one workspace, chosen at creation. Source: [Console API overview](https://opencode.ai/docs/console/api#api-keys).
- Keys can expire (1 to 365 days or never). Revoked and expired keys return `401`. Source: [Console API overview](https://opencode.ai/docs/console/api#api-keys), [Revocation](https://opencode.ai/docs/console/api#revocation).

### Key scopes

- Permission levels: **All**, **Restricted** (choose resources at None / Read / Write), **Read only** (read every resource, but cannot call models). Source: [Console API, Permissions](https://opencode.ai/docs/console/api#permissions).
- Relevant resources: **Models** (Read lists, Request calls), **Usage** (Read). Source: [Restricted keys](https://opencode.ai/docs/console/api#restricted-keys).
- A key never exceeds its owner's role. Requests outside the key's permissions return `403`. Source: [Permissions, Limitations](https://opencode.ai/docs/console/api#limitations).
- Usage export requires **Usage › Read**; members (non-owner/admin) get `403`. Source: [Usage export API](https://opencode.ai/docs/console/api/usage-export#authentication).

### Usage meter (`/inference/go/v1/usage`)

- Response shape: `{ "usage": { "rolling", "weekly", "monthly" } }`, each with `status` (`ok` or `rate-limited`), `percent` (integer 0 to 100), `resetsAt` (ISO 8601). Source: [Go docs, Usage](https://opencode.ai/docs/console/go#usage-limits).
- Windows: rolling 5-hour = 20% of monthly allowance; weekly = 50%, resets Monday 00:00 UTC; monthly resets at paid-period start. Source: [Go docs, Usage limits](https://opencode.ai/docs/console/go#usage-limits).
- Errors on this endpoint: `401` (no/invalid key), `403` with `{"type":"error","error":{"type":"EntitlementError","message":"OpenCode Go subscription required."}}`. Source: [Go docs, Usage](https://opencode.ai/docs/console/go#usage-limits).
- Implementation (same behavior, different path): `opencode.ai/zen/go/v1/usage` returns `200` with `Content-Type: application/json`, `AuthError` `401` ("Unauthorized"), and `EntitlementError` `403`. Source: [usage.ts at b471c2b](https://github.com/anomalyco/opencode/blob/b471c2b4495747353af768fbf2e0790c9d820ce2/packages/console/app/src/routes/zen/go/v1/usage.ts).
- The API reports `status: rate-limited` at 100% and returns it as a normal `200` reading, not an HTTP `429`. Source: [usage.ts](https://github.com/anomalyco/opencode/blob/b471c2b4495747353af768fbf2e0790c9d820ce2/packages/console/app/src/routes/zen/go/v1/usage.ts) and [Go docs](https://opencode.ai/docs/console/go#usage-limits).

### Limits on the Console API

- Console API: **300 requests per minute per account**, shared across its endpoints. Personal keys count against their owner. Source: [Usage export API, Limits](https://opencode.ai/docs/console/api/usage-export#limits).
- Usage export: `429` with `Retry-After` (seconds). Source: [Usage export API, Errors](https://opencode.ai/docs/console/api/usage-export#errors).

### Caching

- Usage export and Console model list are never cached: `Cache-Control: private, no-store`. Source: [Usage export API, Response](https://opencode.ai/docs/console/api/usage-export#response) and [Console model list](https://opencode.ai/docs/console/api/models#console-model-list).
- Prompt caching: inference responses report `cache_read` and `cache_write` tokens; cost fields are in `usage.opencode`. Source: [Inference API, Cost](https://opencode.ai/docs/console/api/inference#cost).

### Error codes (documented)

| Status | Where | Meaning |
| --- | --- | --- |
| 401 | Usage meter, Console API, model list | No credentials, or expired/revoked key |
| 403 | Usage meter | `EntitlementError`: no active Go subscription |
| 403 | Any API | Key lacks the permission for that resource; free-tier models from outside OpenCode |
| 400 | Usage export | Bad `range` or `user_id` |
| 429 | Usage export | Over rate limit; use `Retry-After` |
| 503 | Usage export | Daily totals not ready; retry later |

Sources: [Usage export, Errors](https://opencode.ai/docs/console/api/usage-export#errors), [Model list, Errors](https://opencode.ai/docs/console/api/models#errors), [Inference API, Authentication](https://opencode.ai/docs/console/api/inference#authentication).

### Quota exhaustion on model requests

- When a Go window is used up, OpenCode's client receives a `429` with body containing `GoUsageLimitError`, and reads `retry-after` (seconds) for the reset time. Source: [opencode session/retry.ts](https://github.com/anomalyco/opencode/blob/03bff650/packages/opencode/src/session/retry.ts) (v1 code).
- Newer OpenCode (v2) classifies this as a quota error and does not retry. Source: [PR #49195](https://github.com/anomalyco/opencode/pull/49195) and [PR #57897](https://github.com/anomalyco/opencode/pull/57897). PR #49195 is still open; treat v2 behavior as merged-per-comment, not confirmed by me.
- Free-tier exhaustion uses `FreeUsageLimitError` with `429`. Source: [retry.ts](https://github.com/anomalyco/opencode/blob/03bff650/packages/opencode/src/session/retry.ts).
- Extra Usage can keep requests flowing after a Go limit, if the workspace has balance. Source: [Go docs, Usage beyond limits](https://opencode.ai/docs/console/go#usage-beyond-limits).

## ASSUMPTIONS

- **Read-only key for goscope:** a key with only **Usage › Read** should be enough for the Console usage export. Assumed from the permission table; not tested with a real key.
- **Go usage meter works with a Restricted key:** the docs say "use the same key you use for Go" but do not state required permissions for `/inference/go/v1/usage`. Assumed it requires only a valid subscriber key; not verified.
- **No ETag support:** no docs mention `ETag`, `Last-Modified`, or `Cache-Control` for `/inference/go/v1/usage`. Assumed to be uncached/no ETag; not checked with a live request.
- **Polling interval:** no documented limit on the usage meter. Community code uses 5 to 15 minute intervals (for example [sub2api opencode_go_usage.go](https://github.com/Wei-Shaw/sub2api/blob/main/backend/internal/service/opencode_go_usage.go), minimum interval 5 minutes). Choice of interval is a guess.
- **Outage behavior:** Go outages have appeared as multi-hour `429` with large `retryAfterMs` (community reports: [#47613](https://github.com/anomalyco/opencode/issues/47613), [#54768](https://github.com/anomalyco/opencode/issues/54768)). Whether this is a quota or an outage is not confirmed by OpenCode.

## OPEN QUESTIONS

1. Does `/inference/go/v1/usage` support `ETag`, `Cache-Control`, or `Retry-After` on its own responses? Needs a live `curl -i` with a Go key (never paste the key).
2. Which path is canonical: docs say `https://opencode.ai/inference/go/v1/usage`; source and PRs use `https://opencode.ai/zen/go/v1/usage`. Both appear to work; confirm which one goscope should call.
3. Does the usage meter itself return `429` when polled too often? Not documented.
4. Is there a documented per-model or USD breakdown for Go usage? Not in docs. Open feature request: [issue #63925](https://github.com/anomalyco/opencode/issues/63925). Per-request `opencode.allowance` in inference responses is the only documented per-request cost signal.
5. Can a restricted key be limited to Usage › Read and still call the Go usage meter? Needs a test with a real key.
   - **Resolved (user report, live test with a real key):** the **Read only** permission level is the minimum the Go usage meter needs. Setup text should recommend a Read only key.
6. Exact error body for a Go outage (not a limit) is undocumented.
