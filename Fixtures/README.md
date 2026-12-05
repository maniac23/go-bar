# Fixtures

Redacted OpenCode Go responses used as test inputs. They are data only; no test
expectations live here.

| File | Source | Captured |
| --- | --- | --- |
| `meter.json` | `GET https://opencode.ai/inference/go/v1/usage` | 2026-12-04 09:36 UTC |
| `usage-export.csv` | `GET https://opencode.ai/console/api/v2/usage/export?range=30d` | 2026-12-04 09:49 UTC |
| `models.json` | `GET https://opencode.ai/inference/go/v1/models` | 2026-12-04 09:36 UTC |

Captured on a personal OpenCode Go account with a Read only key (issues #7 and #22).
Redaction replaced the single `user_id` with `user_01GOSCOPE00000000000000000` and the
single `user_name` (an email address) with `user@example.com`. Dates, models, token
counts, and costs are untouched, so `cost_micro_cents` remains `cost_usd × 100,000,000`.

When the package lands (ADR 0005), these files move into the resources of
`GoScopeTestSupport` and load through `Bundle.module`. Synthetic edge cases — malformed
rows, empty files, 401/403/429 bodies — are authored next to them at that point.

## Known shape differences

- `models.json` is the Go catalog (37 models) and does not list the free models that
  appear in the export: `deepseek-v4.1-flash-free`, `seaglass-alpha-free`, and
  `beam-free`. One export row, `beam-free`, is also attributed to provider
  `opencode-go` with zero cost. Free-model detection therefore cannot rely on a catalog
  join alone.
- A model's `go` field is an object: `{ monthly_usage, training, zdr, limited_regions,
  featured }`. `monthly_usage` is `null` for the two contributor models.
