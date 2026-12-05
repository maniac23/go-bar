# Research: Keychain, sandboxing, local data privacy, and distribution

Ticket: maniac23/goscope #6. Scope: store the OpenCode Go API key for a macOS 26+ menu bar app (SwiftUI, SwiftData).

Legend: **[V]** verified against a cited source. **[A]** assumption, not verified against a source here. **[Q]** open question.

## Short answer

- Store the key as a `kSecClassGenericPassword` item in the **data protection keychain** (`kSecUseDataProtectionKeychain = true`), with `kSecAttrAccessible = kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. Do not put the key in SwiftData, UserDefaults, or plain files.
- The App Sandbox is **optional** for Developer ID apps and **required** for the Mac App Store. Sandboxing is the simpler path if you want the App Store later; if you ship only outside the store, it is your choice.
- If the app is sandboxed, it needs `com.apple.security.network.client` to call the OpenCode Go API. SwiftData stores its data in the app container.
- Developer ID + notarization is the realistic distribution path for a menu bar utility. It costs the $99/year Apple Developer Program fee. Updates must be handled by you; Sparkle 2 is the usual choice and works in sandboxed apps with extra XPC setup.

## 1. Keychain storage

| Item | Status | Detail | Source |
| --- | --- | --- | --- |
| Use a generic password item for an API key | [V] | `kSecClassGenericPassword` is the item class for generic secrets. Items are unique by service + account (+ access group / synchronizable on macOS). | Apple, `kSecClassGenericPassword`: https://developer.apple.com/documentation/security/ksecclassgenericpassword |
| Data protection keychain on macOS | [V] | `kSecUseDataProtectionKeychain = true` makes a macOS item behave like an iOS keychain item. `kSecAttrAccessible` and `kSecAttrAccessGroup` only apply on macOS when this key (or `kSecAttrSynchronizable`) is true. | Apple, `kSecUseDataProtectionKeychain`: https://developer.apple.com/documentation/security/ksecusedataprotectionkeychain ; `kSecAttrAccessGroup`: https://developer.apple.com/documentation/security/ksecattraccessgroup |
| Accessibility level | [V] | `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`: readable only while the device is unlocked; does not migrate to another device. | Apple: https://developer.apple.com/documentation/security/ksecattraccessiblewhenunlockedthisdeviceonly |
| `kSecAttrAccessControl` | [V] | Attaches access conditions (e.g. user presence). It is mutually exclusive with `kSecAttrAccess`. Calls can block, so run them off the main thread. | Apple, `kSecAttrAccessControl`: https://developer.apple.com/documentation/security/ksecattraccesscontrol ; `SecAccessControlCreateWithFlags`: https://developer.apple.com/documentation/security/secaccesscontrolcreatewithflags(_:_:_:_:) |
| Legacy ACL prompts | [V] | With the legacy (file-based) keychain, the system prompts the user for an app not on the item's trusted list, offering Deny / Allow / Always Allow. | Apple, Access Control Lists: https://developer.apple.com/documentation/security/access-control-lists |
| Access groups | [V] | An app's access groups are its `keychain-access-groups` entitlement, its app ID, and its app-group entitlement, in that order. Items default to the app's first group. | Apple, `kSecAttrAccessGroup` (above) |

**Recommended query (menu bar app, single key, no biometric prompt):**

- `kSecClass`: `kSecClassGenericPassword`
- `kSecAttrService`: your bundle identifier (or `"com.maniac23.gobar.opencode-api-key"`), a fixed string
- `kSecAttrAccount`: a fixed account name, e.g. `"opencode-go-api-key"`
- `kSecValueData`: the key as UTF-8 data
- `kSecUseDataProtectionKeychain`: `true`
- `kSecAttrAccessible`: `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`

Skip `kSecAttrAccessControl` with user presence unless you want the user to authenticate on every read. That setting adds a prompt on each access.

Prompt behavior:

- [A] Items created by the app with the data protection keychain should not show a per-app "allow access" dialog, because the app is the item's owner. Validate on a signed build (macOS 26): first run, relaunch, and after a re-signed update.
- [A] With the legacy keychain, a re-signed binary (for example a Sparkle update signed with a different identity) may trigger an "app wants to use your keychain" prompt. Keep one signing identity across releases.
- [Q] Whether the data protection keychain on a non-sandboxed, Developer ID app needs a specific `keychain-access-groups` entitlement. Confirm on a real build.

**Never** paste or log the real key. Read it into memory only when calling the API, and keep it out of SwiftData models, logs, and crash reports.

## 2. App Sandbox

| Item | Status | Detail | Source |
| --- | --- | --- | --- |
| Sandbox is required on the Mac App Store | [V] | Mac App Store: sandboxing required. Outside the store: recommended. | Apple, Distributing software on macOS (feature table): https://developer.apple.com/macos/distribution/ |
| Sandbox rules for MAS | [V] | MAS apps must be sandboxed, use Xcode packaging, not auto-launch without consent, not install extra code, and use the Mac App Store for updates. | Apple, App Review Guidelines 2.4.5: https://developer.apple.com/app-store/review/guidelines/ |
| Container directory | [V] | A sandboxed app gets a container directory with unrestricted read/write. It does not get the whole home folder. Use `FileManager.url(for:in:appropriateFor:create:)`. | Apple, Protecting user data with App Sandbox: https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox |
| Outbound network | [V] | Outgoing connections need `com.apple.security.network.client`. Without it, a sandboxed app is denied `network-outbound`. | Apple, Discovering and diagnosing App Sandbox violations: https://developer.apple.com/documentation/security/discovering-and-diagnosing-app-sandbox-violations ; Sparkle sandboxing note: https://sparkle-project.org/documentation/sandboxing/ |
| Verify sandbox | [V] | `codesign -dvvv --entitlements - <app>` shows `com.apple.security.app-sandbox = true`. | Apple, Protecting user data with App Sandbox (above) |
| SwiftData store | [A] | A sandboxed app's SwiftData store lives in the container (`~/Library/Containers/<bundle-id>/Data/Library/Application Support/`). Unsandboxed, it lives in `~/Library/Application Support/`. Confirm the path on a real build. | Container rule above; SwiftData path not verified against an Apple page |
| Keychain under sandbox | [A] | Keychain items are not restricted by the sandbox container; no extra entitlement is needed for a single-app keychain item. Confirm on a sandboxed build. | Not verified against a source here |

What the sandbox restricts for this app (assumption): the app talks to the OpenCode Go HTTPS API, so it needs `network.client`. It does not need file access beyond its container unless you add an export feature (use `user-selected.read-write` then).

## 3. Developer ID notarized distribution vs. Mac App Store

| Topic | Developer ID (outside MAS) | Mac App Store | Source |
| --- | --- | --- | --- |
| Program | Apple Developer Program (required for Developer ID certificates) | Apple Developer Program | Apple, Distributing software on macOS: https://developer.apple.com/macos/distribution/ |
| Cost | $99 per year program fee | $99 per year program fee (commission on paid sales not checked here) | Apple Developer Program page ($99 annual membership): https://developer.apple.com/programs/ |
| Hosting and payment | You host and manage downloads and billing | Hosted by Apple; Apple handles payment and billing support | Apple, Distributing software on macOS (table): https://developer.apple.com/macos/distribution/ |
| Sandbox | Recommended | Required | Same table |
| Signing | Developer ID Application certificate | Mac App Store distribution certificate (via Xcode) | Apple, Developer ID notarization: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution |
| Notarization | Required for user-friendly Gatekeeper launch. Needs Hardened Runtime, a Developer ID cert, a secure timestamp, no `get-task-allow`, and valid entitlements. | Not applicable; App Review replaces it | Apple, Notarizing macOS software: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution |
| Hardened Runtime | Required for notarization | Not applicable (App Review) | Apple, Resolving common notarization issues: https://developer.apple.com/documentation/security/resolving-common-notarization-issues |
| Updates | You provide them (e.g. Sparkle) | Must use the Mac App Store; other update mechanisms are not allowed | Apple guidelines 2.4.5(vii) (above) |
| Review | Automated notarization scan | App Review; more restrictions (e.g. no auto-launch without consent, no background processes after quit) | Apple guidelines 2.4.5 (above) |

Developer ID notarization is the realistic path for this menu bar utility if you want Sparkle-style updates and fewer restrictions. The Mac App Store path forbids Sparkle and requires sandboxing.

### Sparkle (update mechanism for Developer ID)

- [V] Sparkle 2 supports sandboxed apps. It bundles XPC services: `Installer.xpc` is required for sandboxed apps; `Downloader.xpc` is only needed if the app does **not** have `network.client`. Setup needs a mach-lookup temporary exception and `SUEnableInstallerLauncherService` in Info.plist. Source: https://sparkle-project.org/documentation/sandboxing/
- [V] Sparkle 1 does not support sandboxed apps. Source: same page.
- [V] If you sign Sparkle manually, re-sign its XPC services with the Hardened Runtime. Archive/export in Xcode handles this. Source: same page.
- [A] Use Sparkle with a Developer ID signature and EdDSA-signed appcast. The `macos-release` and `macos-auto-update` skills in this environment cover the steps.

## ASSUMPTIONS

1. The app will be distributed as Developer ID notarized (not MAS) for the first release.
2. The OpenCode Go API is reachable over HTTPS, so `com.apple.security.network.client` is the only network entitlement needed.
3. Keychain behavior (no per-app prompt for data protection items; prompts for legacy items after re-sign) is inferred from Apple's ACL and access group docs, not observed in a test build.
4. SwiftData store paths follow the standard container layout.

## OPEN QUESTIONS

1. Does the data protection keychain on a Developer ID, non-MAS, sandboxed app need an explicit `keychain-access-groups` entitlement on macOS 26? (Test on a signed build.)
2. Should the app be sandboxed from day one, or stay unsandboxed for Developer ID and only sandbox if a MAS build is planned? (Sandboxing costs little for a single outbound-HTTPS app.)
3. Is there any app-specific reason to expose the key to other apps (access groups or app groups)? If not, do not.
4. Does Apple's current notarization service have any new requirement for macOS 26 (e.g. stricter Hardened Runtime checks)? Not checked here.

## Sources

- Apple, App Sandbox: https://developer.apple.com/documentation/security/app_sandbox
- Apple, Protecting user data with App Sandbox: https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox
- Apple, Discovering and diagnosing App Sandbox violations: https://developer.apple.com/documentation/security/discovering-and-diagnosing-app-sandbox-violations
- Apple, Notarizing macOS software before distribution: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution
- Apple, Resolving common notarization issues: https://developer.apple.com/documentation/security/resolving-common-notarization-issues
- Apple, Distributing software on macOS: https://developer.apple.com/macos/distribution/
- Apple, App Review Guidelines (2.4.5): https://developer.apple.com/app-store/review/guidelines/
- Apple, Apple Developer Program ($99/year): https://developer.apple.com/programs/
- Apple, kSecClassGenericPassword: https://developer.apple.com/documentation/security/ksecclassgenericpassword
- Apple, kSecUseDataProtectionKeychain: https://developer.apple.com/documentation/security/ksecusedataprotectionkeychain
- Apple, kSecAttrAccessGroup: https://developer.apple.com/documentation/security/ksecattraccessgroup
- Apple, kSecAttrAccessControl: https://developer.apple.com/documentation/security/ksecattraccesscontrol
- Apple, kSecAttrAccessibleWhenUnlockedThisDeviceOnly: https://developer.apple.com/documentation/security/ksecattraccessiblewhenunlockedthisdeviceonly
- Apple, Access Control Lists: https://developer.apple.com/documentation/security/access-control-lists
- Sparkle, Sandboxing: https://sparkle-project.org/documentation/sandboxing/

Note: several Apple documentation pages were fetched through Context7 (Apple Security docs mirror) because the developer.apple.com pages do not render in the plain fetcher. Quotes and facts were checked against those excerpts.
