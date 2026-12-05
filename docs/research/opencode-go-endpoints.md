# OpenCode Go: usage and model endpoints

Ticket: maniac23/goscope #2. Checked on 2026-12-04.

Sources:
- Go docs: https://opencode.ai/docs/go (sections "Usage limits", "Endpoints", "Usage")
- Model list API: https://opencode.ai/docs/console/api/models
- Inference API and cost fields: https://opencode.ai/docs/console/api/inference
- Live check: `GET https://opencode.ai/inference/go/v1/models` (no key) and `GET https://opencode.ai/inference/go/v1/usage` (no key).

No API keys were used or recorded here.

## VERIFIED

### 1. Usage endpoint (for current limits)

- **URL:** `https://opencode.ai/inference/go/v1/usage`
- **Method:** `GET`
- **Auth:** `Authorization: Bearer <key>`. Use the subscriber's personal API key or a service account key. On Go Teams, any member's personal key works. Source: Go docs, "Usage".
- **Errors:** `401` with no or invalid key (confirmed live with a dummy key). `403` when the key is not covered by Go, for example no active subscription. Body: `{ "type": "error", "error": { "type": "EntitlementError", "message": "..." } }`.
- **Response shape** (documented example):

```json
{
  "usage": {
    "rolling": { "status": "ok", "percent": 30, "resetsAt": "2026-11-21T15:00:00.000Z" },
    "weekly":  { "status": "rate-limited", "percent": 100, "resetsAt": "2026-11-23T00:00:00.000Z" },
    "monthly": { "status": "ok", "percent": 50, "resetsAt": "2026-12-01T00:00:00.000Z" }
  }
}
```

| Field | Type | Unit / meaning |
| --- | --- | --- |
| `usage.rolling` | object | 5-hour limit |
| `usage.weekly` | object | weekly limit |
| `usage.monthly` | object | monthly allowance |
| `status` | string | `ok` or `rate-limited` (limit used up) |
| `percent` | integer | whole number, 0 to 100, share of the limit used |
| `resetsAt` | string | ISO 8601 UTC timestamp |

Reset timing (from the docs):
- `rolling`: the window starts at first use of the allowance and lasts 5 hours. Before it starts, `resetsAt` is 5 hours from now.
- `weekly`: resets Monday 00:00 UTC.
- `monthly`: resets when a new paid period starts.

Limit sizes: 5-hour = 20% of monthly allowance; weekly = 50% of monthly allowance.

### 2. Models endpoint (for model info)

- **URL:** `https://opencode.ai/inference/go/v1/models`
- **Method:** `GET`
- **Auth:** optional. Without a key it returns the public Go catalog. With a key it returns the models that workspace can use. Send the key as `Authorization: Bearer` or `x-api-key`.
- **Live check:** returned 37 models with no key.
- **Response shape:** OpenAI list shape: `{ "object": "list", "data": [ ... ] }`.
- **Item fields (live):** `id`, `object`, `created`, `owned_by`, `name`, `canonical_id`, `type` (`chat`, `decision`, `embedding`), `description`, `family`, `open_weights`, `knowledge`, `release_date`, `last_updated`, `modalities`, `capabilities`, `limit`, `cost`, `api`, `recommended_api`, `go`.
- **Units:**
  - `cost.text.input.price`, `cost.text.output.price`, and cache prices are US dollars per 1M tokens. `0` means free.
  - `limit.context` and `limit.output` are token counts.
- **Go-specific block `go`:**
  - `monthly_usage`: object with `go`, `go-plus`, `go-teams`. These are the monthly limit per plan, in dollars (e.g. `15` = $15). Docs: "$15 limit". Example live value: `{"go": 15, "go-plus": 60, "go-teams": 20}`.
  - `training` (bool), `zdr` (bool), `limited_regions` (bool), `featured` (bool, when present).
- **Note:** `monthly_usage` is absent for `iceman-contributor-free` and `beam-contributor`.

### 3. Per-request usage (alternative source)

Every Go response includes `usage.opencode.allowance`: how much that request counted toward the limits, in dollars of the plan's monthly limit (Inference API docs, "Cost"). Source: https://opencode.ai/docs/console/api/inference

### 4. Console model list (not Go-only)

`GET https://opencode.ai/console/api/v1/models` needs a key with Models › Read. It lists every provider, including `opencode-go`. Source: https://opencode.ai/docs/console/api/models. Not needed for Go-only use.

## ASSUMPTIONS

- **A1.** The `percent` in `usage` is computed against the same limits as the docs (20% / 50% / monthly). Docs describe the meaning but give no numeric example beyond the sample.
- **A2.** `monthly_usage` values are in dollars, as the docs' "$15 limit" examples imply. Not confirmed against a dollar field in a live response.
- **A3.** The usage response shape matches the documented example exactly. I could not call it with a real key, so I did not confirm the live payload. Field names and types above come from the docs.
- **A4.** `resetsAt` is always UTC ISO 8601 (the example ends in `Z`).

## OPEN QUESTIONS

- **Q1.** Are there additional fields in the live usage response (e.g. `plan`, `allowance` totals in dollars)? Not documented. Needs a call with a real key, done by the user, not pasted here.
- **Q2.** Is there a rate limit on the usage endpoint? Not documented.
- **Q3.** Is the usage endpoint's behavior for Go Teams members (per-member allowance) the same shape? Docs say the key is "any member's personal API key" but do not show a Teams response.
- **Q4.** Source-level confirmation (anomalyco/opencode repo) was not checked in this pass. Docs are the primary source here.
- **Q5.** The models list changes over time (e.g. `glm-5.4`, `minimax-m4` are in the live list but not in the docs' model tables). The app should not hard-code the model set.
