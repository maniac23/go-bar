# 0005 — Testing seams and package layout

- **Status:** Accepted
- **Date:** 2026-12-05
- **Ticket:** [#24](https://github.com/maniac23/goscope/issues/24)

## Context

Issue #10 fixed two targets — a pure Swift core and the app — but not how they are built or where the tests run. Nothing in the repository is compiled yet. The decisions that follow are expensive to unwind once code depends on them: whether the core is a package or a framework target, where the SwiftData adapter lives, what the network seam is, and what the app is allowed to import.

The core must stay pure: no AppKit, no SwiftData, no wall clock, no network, no Keychain. Tests must run without launching the app, signing a build, or reaching the network.

## Decision

**Targets.** One local Swift package with three targets:

- `GoScopeCore` — domain types, `GoAPIClient`, `HTTPTransport`, the meter/models JSON parsers and the export CSV parser, forecast math, status derivation, and the single `@Observable` store. It also declares the protocols it depends on: history store, clock, preferences, Keychain, login item.
- `GoScopeData` — SwiftData `VersionedSchema` v1, its migration plan, and the adapters implementing the core's history protocols.
- `GoScopeTestSupport` — hand-written fakes (API client, transport, clock, Keychain, preferences, login item), fixture loading, and builders. Linked only by test targets.

The app links `GoScopeCore` and `GoScopeData` and owns only views, the status item, the panel, and the system adapters with no logic worth testing. Tests are `GoScopeCoreTests` and `GoScopeDataTests`; both run with `swift test`.

**Network seam, two levels.** Callers depend on `GoAPIClient` (`usage()`, `usageExport(range:)`, `models()`). The real client takes an `HTTPTransport` (`send(URLRequest) async throws -> (Data, HTTPURLResponse)`). Tests use the protocol fake for store, forecast, refresh, and status logic, and the transport stub with canned bytes and status codes to prove decoding, CSV parsing, and 401/403/429/5xx/offline mapping. No `URLProtocol` and no mocking library.

**Persistence seam.** The core defines read/write history protocols; logic tests use in-memory fakes. The SwiftData adapter is tested in `GoScopeDataTests` against an in-memory `ModelContainer` for upsert-replace and pruning semantics.

**Time and cadence.** A clock (`now()`) and an explicit `Calendar` are injected. Tests use a manual clock and a fixed time zone. The core coordinator exposes `refresh(.meter | .export | .models)` and a launch/wake entry point with a single-flight guard; the OS timer, background scheduler, and wake notifications are thin app-side adapters and are not unit-tested. No virtual-time scheduler in v1.

**Framework.** Swift Testing only, for unit and integration tests. XCTest is reserved for UI automation, of which there is none.

**OS boundaries.** Keychain, preferences, login item, and history each sit behind a small protocol. Tests exercise state transitions through fakes; the real adapters are not automated. Live network, Keychain prompts, `SMAppService`, panel placement and focus, activation policy, status item rendering, animations, performance, and SwiftData migrations are manual QA on an installed, ad-hoc-signed build. No live-API tests, even behind an environment flag; [#25](https://github.com/maniac23/goscope/issues/25) proves the real API.

**Gate.** `swift test` green is the required check. Coverage is measured but not gated by a percentage. The spec carries a traceability list mapping every ADR 0001 rule and every status-precedence row to at least one named test.

## Considered options

- **A framework target inside one `.xcodeproj`.** Works, but tests then run through `xcodebuild` with a host app, and nothing stops the core from importing AppKit.
- **One app target with core code in a folder.** Fewest moving parts, but "pure core" becomes a convention rather than a compiler-enforced boundary.
- **`URLProtocol` interception.** Avoids an `HTTPTransport` protocol, but intercepts globally, fights async/await under concurrency, and hides which request was made.
- **All logic exercised through SwiftData in memory.** Removes fake stores, but makes every forecast and status test depend on a persistence framework and its container setup.
- **XCTest for familiarity.** Loses parameterized tests and `#require`, which fit the forecast ladder and precedence table directly.
- **A virtual-time scheduler.** Would test the 5-minute cadence itself, but the cadence is a preference, not a guarantee, and overlap/catch-up/stale are testable through the coordinator's entry points.

## Consequences

- Every tested line runs under `swift test` without an app, signing, or a simulator.
- The package boundary makes a core that imports AppKit or SwiftData a compile error.
- Three targets and one-way imports must be maintained; the app cannot be tested by the package.
- Fixtures live in `GoScopeTestSupport` as resources and are shared by both test targets. Until [#22](https://github.com/maniac23/goscope/issues/22) commits the redacted captures, fixture files are synthetic and use the same names and shapes; the captures replace them without changing tests.
- A bug found only by manual QA argues for a new seam, not for adding UI automation.
- The count of named tests, not the coverage percentage, is what the spec checks against decided rules.
