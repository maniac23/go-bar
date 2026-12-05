# OpenCode Go usage export, reset periods, and account association

Ticket: maniac23/goscope#3. Checked 2026-12-04 against the OpenCode docs source and live docs pages.

## Short answer

- Yes, there is a usage export: `GET https://opencode.ai/console/api/v2/usage/export?range=7d|30d|90d`, returning CSV.
- It is **daily, not per request**. One row per UTC day, member or service account, provider, and model. It has no timestamp per request and no session ID.
- It has **no pagination**. The whole range comes back as one CSV, capped at 90 days.
- The live allowance meter is separate: `GET /inference/go/v1/usage` returns **percent used and reset time** for the 5-hour, weekly, and monthly limits, not history and not dollars.
- Export and meter cannot be reconciled exactly from public docs. Export gives dollars per model per day; the meter is a percentage of per-model limits over rolling windows.
- Account association is good at the workspace level: each row has `user_id` and `user_name`. A member's personal key gets `403`, so the export needs an owner/admin personal key or a service account key with **Usage › Read**.

## VERIFIED

### Usage export (official)

Source: [usage-export.mdx in anomalyco/opencode](https://github.com/anomalyco/opencode/blob/dev/services/site/src/docs/content/console/api/usage-export.mdx), also published at [opencode.ai/docs/console/api/usage-export](https://opencode.ai/docs/console/api/usage-export). Added in commit `b6973f1b7` (2026-11-25, "docs(console): document the usage export API (#66420)").

- Endpoint, bearer auth with `oc_sk_...`, `range` of `7d`, `30d`, or `90d` (UTC days including today), and optional `user_id`.
- CSV columns: `day`, `user_type`, `user_id`, `user_name`, `provider`, `model`, `requests`, `input_tokens`, `output_tokens`, `cache_read_tokens`, `cache_write_5m_tokens`, `cache_write_1h_tokens`, `cost_micro_cents`, `cost_usd`.
- Cost: `cost_micro_cents` is an integer, `100000000` = $1. `cost_usd` is the same value as an exact decimal.
- Free-model requests and requests made through members' own Claude Code, Codex, or OpenCode subscriptions appear with zero cost. Web search and other hosted services are not included.
- Totals can trail new requests by about a minute. Today's rows keep growing until midnight UTC.
- Limits: at most 90 days per export; 300 requests/minute per account, shared with other Console API endpoints; `429` carries `Retry-After`; `503` means daily totals are not ready yet.
- Errors: `400` bad `range` or `user_id`; `401` no or invalid key; `403` key lacks **Usage › Read**, or it is a member's personal key and the member is not an owner or admin.
- Keys: a key exports the workspace it was created in. Service account keys (Settings › Service accounts) default to **All**. Members' personal keys cannot read workspace usage.

Source for keys and permissions: [console/api index](https://github.com/anomalyco/opencode/blob/dev/services/site/src/docs/content/console/api/index.mdx) (live: [opencode.ai/docs/console/api](https://opencode.ai/docs/console/api)).

### Go allowance meter (official)

Source: [console/go.mdx](https://github.com/anomalyco/opencode/blob/dev/services/site/src/docs/content/console/go.mdx) (live: [opencode.ai/docs/go](https://opencode.ai/docs/go)).

- The 5-hour limit is 20% of the monthly allowance. The window starts at first use and lasts five hours.
- The weekly limit is 50% of the monthly allowance. It resets Monday 00:00 UTC.
- The monthly allowance resets when a new paid period starts.
- Per-model monthly limits: `$1.50` on a `$15` model uses 10% of the allowance. Each model's `go.monthly_usage` appears in the models API ([models.mdx](https://github.com/anomalyco/opencode/blob/dev/services/site/src/docs/content/console/api/models.mdx)).
- Each Go inference response reports `opencode.allowance`, the request's cost in dollars of the plan's monthly limit ([inference.mdx](https://github.com/anomalyco/opencode/blob/dev/services/site/src/docs/content/console/api/inference.mdx)).
- `GET /inference/go/v1/usage` returns `rolling`, `weekly`, and `monthly`, each with `status`, `percent` (integer 0–100), and `resetsAt` (ISO 8601). Requests without a valid key get `401`; no subscription gets `403` `EntitlementError`. This is in the Go docs above, and the handler is [zen/go/v1/usage.ts](https://github.com/anomalyco/opencode/blob/b471c2b4/packages/console/app/src/routes/zen/go/v1/usage.ts) (older commit).

### Community-observed behavior (not official)

- [zhzy0077/opencode-go-export](https://github.com/zhzy0077/opencode-go-export) documented an older variant of the export on 2026-09-27. Its columns differ: no `cost_usd`, and `output_tokens` is described as including reasoning tokens. Treat it as historical.
- Issue [anomalyco/opencode#50912](https://github.com/anomalyco/opencode/issues/50912) (closed "not planned") reported that `usedMicroCents` in the web app's Go status is `base × Σ(model usage / model limit)`, not dollars, and that export rows were missing for about 2.7 days after a cutover. Both observations are from one reporter's account.
- Issue [anomalyco/opencode#43983](https://github.com/anomalyco/opencode/issues/43983) (open) asked for Go usage history through an API key. It is still open, which is consistent with the export being a new Console-key feature rather than the inference key.

## Field-by-field answers

| Question | Answer | Status |
| --- | --- | --- |
| Requests | `requests`, count per day/user/provider/model | VERIFIED |
| Input / output / cache tokens | `input_tokens`, `output_tokens`, `cache_read_tokens`, `cache_write_5m_tokens`, `cache_write_1h_tokens` | VERIFIED |
| Model | `model` | VERIFIED |
| Timestamp | Only `day` (UTC date). No per-request time. `last_active_at` is in the third-party variant only | VERIFIED for day; per-request timestamp NOT available |
| Cost | `cost_micro_cents`, `cost_usd` | VERIFIED |
| Granularity | Day × user × provider × model | VERIFIED |
| Pagination | None; single CSV; max 90 days | VERIFIED |
| Session ID | Not in export | VERIFIED (absent) |
| Reset alignment | Export is by UTC day; rolling 5-hour window cannot be rebuilt exactly | VERIFIED (absence), inference is ASSUMPTION |

## ASSUMPTIONS

- The export's `cost_usd` is the dollar amount that feeds the allowance. The docs do not say this. The reporter in #50912 suggests it reconciles, but with one account and a percentage-sum check.
- Weekly usage can be approximated by summing UTC days from the most recent Monday. Rolling 5-hour usage cannot be rebuilt from daily rows.
- Go's rows use `provider` = `opencode-go`. The official example only shows `opencode`. The Console models list has an `opencode-go` group, but the export doc does not confirm the row value.
- A Go subscriber who is the workspace owner can use their personal key with the export.

## OPEN QUESTIONS

1. Which key does GoScope use? The meter endpoint accepts a Go subscriber's personal key or a service account key. The export needs **Usage › Read**, which a member's personal key does not have. A member on Go Teams cannot export; an owner or admin can export the whole workspace.
2. Does the export's `cost_usd`, summed per model and divided by `go.monthly_usage`, match the meter's `percent`? Needs a live test against one account.
3. Does the export include the earlier missing-records window reported in #50912? Current status unknown.
4. Exact `provider` label for Go rows in the export.
5. Whether the live `opencode.ai/docs` pages are the same as the `dev` branch source checked here (checked on live page: yes for export; not all pages were compared).

## Implication for GoScope

- Use `/inference/go/v1/usage` for live limit meters (5-hour, weekly, monthly). It works with the same Go key and needs no Console role.
- Use the export only for history and cost breakdowns, and only with an owner/admin personal key or a service account key with Usage › Read. Show a clear error for `403`, since it means the key lacks permission.
- Do not present export totals as the allowance percentage until open question 2 is tested.
