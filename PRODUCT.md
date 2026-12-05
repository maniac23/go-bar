# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

<!-- GoScope is a native macOS 26 menu bar app. `ios` is the Apple-native bucket in
     Impeccable's platform field, not an iPhone target. -->

## Stack

Native macOS 26 app in Swift and SwiftUI, Swift Charts, SwiftData (30-day history),
Keychain, URLSession with Swift Concurrency. Two targets: a pure Swift core and the
app. Menu bar via `NSStatusItem` + `NSPanel` (ADR 0002). App screens only, so every
surface is built code-first. The repo holds docs only so far — no app target exists yet.

## Users

One person who pays for an OpenCode Go plan and works in OpenCode on their own Mac,
checking allowance between tasks. They created the Read only API key in the OpenCode
Console themselves and are willing to paste it into a menu bar app. Not the target:
Go Teams members whose personal keys cannot read workspace usage, and anyone who
wants to manage their OpenCode account from here. Wider OpenCode Go users are a
plausible later audience — choices should not block them, but no first-release effort
goes into stranger onboarding.

## Product Purpose

A read-only menu bar utility that shows an OpenCode Go subscriber their allowance
without opening the OpenCode web console. It reports the three usage windows (rolling
5-hour, weekly, monthly) with percent used and reset time from the live meter, keeps
its own 30 days of meter readings and usage records, breaks usage down by local day
and model, and projects where the monthly allowance will land at reset.

Success means:

- you are never surprised by a reached limit;
- you can see which days and models account for the usage you see;
- the end-of-window projection is honest enough to act on;
- daily checking happens in the menu bar; the dashboard window is only for digging in.

## Positioning

The only view that pairs OpenCode Go's authoritative meter with history the meter does
not keep, and projects the monthly window from that user's own readings — with an
explicit range and a Low/Medium/High confidence word instead of a time-to-limit date.
A neighboring usage tracker could copy the tables but not the stance: the meter always
wins, dollars never stand in for allowance, and no forecast is shown that the observed
data cannot support. Strictly read-only: it never sends an inference request.

## Operating Context

- Glanced at through a working day on macOS 26. The status item is always present, the
  popover is the daily surface, and the dashboard window is opened deliberately.
- One credential: a personal Go key restricted to Read only, created in the OpenCode
  Console, living on this Mac only.
- The Mac sleeps and wakes; the app catches up on wake and launch, including a login
  launch, and reports stale readings instead of pretending freshness.
- Source data is UTC. History is grouped by the user's local day and labelled as such,
  so one UTC day can split across two local days.
- Two separate sources, never merged into one claimed number: the meter (percent and
  reset, authoritative, no history) and the usage export (CSV per UTC day, user,
  provider, model, best-effort).
- No accounts, no sync, no cloud, no team features.

## Capabilities and Constraints

Confirmed: three-window meter display; per-model requests, tokens, and list-price value;
local-day history over 30 days; monthly forecast with range and confidence; Settings with
sign-out and "Delete all local data"; launch at login as an opt-in login item, off by
default, available only when GoScope runs from an Applications folder; states for 401
(rejected key), 403 (no Go subscription or key permission), offline, stale readings, and
rate-limited shown as 100%; refresh targets of roughly 5 min meter, 30 min export, 24 h
models, as preferences rather than guarantees; no percentage text in the menu bar label.

Constraints: read-only — no inference requests, no OpenCode config edits, no key or
provider management beyond GoScope's own connection; forecasts from the user's own meter
readings only, never generic or per-model request estimates; monetary cost never
represents allowance; reset periods respected; no false precision (5% rounding, no
limit dates); per-model views never claim an allowance share; only HTTPS to OpenCode Go
leaves the Mac; key only in the file-based Keychain; logs hold status codes and timestamps
only; sandboxed, ad-hoc signed, and not notarized for now (ADR 0003); no update checks.

Out of scope for the first release: near-limit notifications or any interrupting alert
(display only), percentage in the menu bar label, exporting local data, general OpenCode
management.

Undecided: distribution beyond personal use, testing strategy, dashboard sections beyond
Overview / Usage history / Models / Forecasts / Settings, exact stale-data thresholds.

## Brand Commitments

The name is GoScope. No logo, app icon, type, or color system exists yet. The commitments
that already bind: read-only, privacy-first (the key stays on your Mac), and honest about
uncertainty in every number shown.

## Evidence on Hand

- `GLOSSARY.md` — the vocabulary later work must use.
- `docs/adr/0001-forecast-method.md`, `0002-status-item-over-menubarextra.md`,
  `0003-unpaid-distribution-file-keychain.md`, `0004-permanent-app-identity.md`.
- `docs/research/` — endpoints, auth and limits, usage export, menu bar lifecycle,
  keychain and distribution: verified facts, assumptions, open questions.
- Real redacted Go meter and export responses captured on a personal account (issue #7
  resolution), not committed to the repo.
- Absent and not to be invented: testimonials, customer names, benchmarks, pricing,
  press, screenshots, brand assets.

## Product Principles

1. The meter is the authority. Derived numbers may explain it, never argue with it.
2. Show uncertainty, not precision you do not have — a range and a confidence word beat
   a made-up date.
3. Read-only by construction: no inference, no config edits, no traffic that is not
   OpenCode Go.
4. Answer the daily question in one glance; depth is one deliberate step away.
5. Local-first and disposable: 30 days of your own data, and sign-out truly removes it.

## Accessibility & Inclusion

No product-specific requirement is established yet. The app follows system appearance
with Light and Dark both supported; nothing beyond platform defaults has been agreed.
