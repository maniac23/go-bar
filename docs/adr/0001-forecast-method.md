# 0001 — Forecast from meter percent, monthly window only

- **Status:** Accepted
- **Date:** 2026-12-04
- **Ticket:** [#9](https://github.com/maniac23/goscope/issues/9)

## Context

- The meter (`GET /inference/go/v1/usage`) is the authoritative source for allowance: a whole-number percent and a reset time per usage window.
- The usage export is daily, per UTC day and model, with requests, tokens, and list-price dollars. It has no intraday timestamps, and the dollars-to-percent conversion is unverified.
- Product rules: forecasts come only from the user's own history; no generic or per-model request estimates; monetary cost never stands in for allowance; reset periods are respected; no false precision.
- Percent is an integer, polled roughly every 5 minutes, and GoScope keeps meter readings for 30 days.
- The monthly window resets on a subscription-anchored date, not the calendar month.

## Decision

1. **Signal.** Forecasts use only percent deltas between stored meter readings. Requests, tokens, and dollars never feed a forecast; they remain history.
2. **Scope.** Only the monthly window is forecast. The rolling and weekly windows show current percent and reset time only.
3. **Segments.** Readings belong to a segment keyed by the monthly window and its `resetsAt`. No delta crosses a reset, a changed `resetsAt` starts a new segment, and no projection extends past `resetsAt`.
4. **Pace.** The point pace is the percent change over the trailing 24 hours of the current segment, or the whole observed segment when younger, expressed as percent per day.
5. **Projection.** Projected usage is the current percent plus pace × hours until reset ÷ 24, capped at 100%.
6. **Warm-up.** A forecast appears once the current segment has at least 12 hours of readings and at least 3 readings that show a percent increase over the previous reading. Before that: "Not enough history yet".
7. **Range.** Samples are completed local days in the current segment with at least 1% usage, plus the latest point pace. Idle days are excluded. The range is the slowest and fastest sample applied to the remaining time, clamped to 0–100%. It appears once at least one completed qualifying day exists, and is omitted when both endpoints round to the same 5%.
8. **Confidence.** Observed days are distinct local days with at least one meter reading in the current segment. **Low:** fewer than 3 observed days, or the fastest sample is 3× or more the slowest (or the slowest is 0). **Medium:** 3–10 observed days with a spread under 3×, or 10+ observed days with a spread of 3× or more. **High:** 10+ observed days with a spread under 3×. A stale reading forces Low.
9. **Rounding.** The projection and range endpoints round to the nearest 5%; 100% stays exact; a projection below 5% is shown as "under 5%". Uncertainty is never expressed as a date.
10. **Irregular usage.** No weekday or time-of-day model. Recompute on every new reading; do not extrapolate across a reset.
11. **Stale readings.** Keep the last forecast, label it "as of {time}", and force Low confidence. If `resetsAt` has already passed, suppress the forecast and show a waiting state.
12. **Cross-window.** The monthly forecast is self-contained. It never warns about the weekly or rolling window; those meters are shown separately.

## Consequences

- The forecast is coarse: integer percent can hide small changes, and an abrupt change in usage can invalidate the projection. The range and confidence word are the only honesty mechanisms.
- A user who starts GoScope mid-period sees no forecast until 12 hours of readings exist. A reinstall starts the warm-up over.
- A monthly-only forecast can look safe while the weekly window blocks usage. Accepted, because all three meters remain visible.
- No forecast is possible without meter readings. The export alone cannot produce one.
- The method is cheap to compute, needs no extra API calls, and is explainable in one sentence.
- History pruning at 30 days can remove early qualifying days from the sample set in a long monthly period. The forecast still works from the recent window.

## Rejected alternatives

- **Export requests or tokens.** No verified conversion to allowance percent, and per-model request estimates are forbidden.
- **Export dollars.** Monetary cost cannot stand in for allowance, and the dollars-to-percent ratio is unverified.
- **Generic or per-model request rates.** Forbidden by the product rules.
- **Time-to-limit dates.** Integer percent cannot support a date without false precision; replaced by projected end-of-window percent.
- **Seasonality (weekday or time-of-day).** Needs more history than the app may have and is hard to explain.
- **Statistical intervals (regression, standard deviation).** Implies more precision than the data supports.
