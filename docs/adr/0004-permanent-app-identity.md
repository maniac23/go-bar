# 0004 — Permanent application identity under io.github.maniac23

- **Status:** Accepted
- **Date:** 2026-12-05
- **Ticket:** [#23](https://github.com/maniac23/goscope/issues/23)

## Context

The display name is GoScope. The bundle identifier is the root of the sandbox container, the `UserDefaults` domain, and the login-item registration. The Keychain service and account are the lookup key for the stored API key; the SwiftData store and log subsystem are additional identities that are cheapest to choose once. The app owns no domain, so `com.maniac23` would be a claim it cannot back.

## Decision

GoScope uses the permanent bundle identifier `io.github.maniac23.goscope`. The Keychain service is `io.github.maniac23.goscope` with account `opencode-go-api-key`, the SwiftData store is `GoScope.store` via `ModelConfiguration("GoScope")`, and the log subsystem is `io.github.maniac23.goscope`. The display name is decoupled from all of them: a rename touches `CFBundleDisplayName`, `CFBundleName`, the Xcode product and module names, About, Settings, and copy only.

Launch at login is a separate, reversible preference and is not part of this identity decision; the spec records it.

## Considered options

- `com.maniac23.goscope`: shorter and conventional, but `maniac23.com` is not confirmed as owned.
- A bundle ID that follows the display name: simple, but a later rename orphans the sandbox container, history, defaults, and login item.
- An opaque ID such as `io.github.maniac23.allowance-meter`: name-proof, but cryptic and harder to support.

## Consequences

- If the GitHub account is renamed, the bundle ID stays `io.github.maniac23`.
- The GitHub repository is `maniac23/goscope`; old `maniac23/go-bar` links redirect.
- Changing the Keychain service or account later hides the stored key rather than deleting it; changing the SwiftData store name orphans history inside the container.
- A paid Developer ID or notarization later does not change the bundle ID.
