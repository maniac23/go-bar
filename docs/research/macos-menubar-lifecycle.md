# macOS menu bar lifecycle, popover, and background refresh (macOS 26)

Ticket: maniac23/goscope #5. Written for a newcomer to macOS. Each claim is tagged **VERIFIED** (Apple docs or a named source, linked), **ASSUMPTION** (reasoned, not checked), or **OPEN** (needs a prototype or Apple confirmation).

## Short answer

GoScope can use `MenuBarExtra` with `.menuBarExtraStyle(.window)` for its popover. It cannot be opened or closed from code through public SwiftUI API, so it will need `MenuBarExtraAccess` or an `NSStatusItem` + `NSPanel` bridge for that. A separate dashboard is a normal `Window` scene opened through `openSettings`-style actions or AppKit, and the app must switch to a regular activation policy to bring it forward. Refresh timers stop while the Mac sleeps and do not run after quit. The 5-minute target is realistic only while the app is running and idle-tolerant. Use `NSBackgroundActivityScheduler` for intervals of 10 minutes or more. The 30- and 1440-minute targets fit well inside that API. A 1440-minute refresh is best run as a scheduled background task so it can happen after a wake.

## 1. MenuBarExtra and popover style

- **VERIFIED.** `MenuBarExtra` renders a persistent control in the system menu bar and is usable while its app is running, regardless of whether the app is frontmost. Source: [MenuBarExtra](https://developer.apple.com/documentation/SwiftUI/MenuBarExtra); WWDC22 "Bring multiple windows to your SwiftUI app" (https://developer.apple.com/videos/play/wwdc2022/10061).
- **VERIFIED.** Two styles exist. `.menu` (the default, `automatic`) is a pull-down menu. `.window` "renders its contents in a popover-like window" and its layout "is similar to that when contained in a normal window." Sources: [MenuBarExtraStyle](https://developer.apple.com/documentation/swiftui/menubarextrastyle), [window](https://developer.apple.com/documentation/swiftui/menubarextrastyle/window).
- **VERIFIED.** Apple's docs say the `.window` style is for "complex or data rich" extras. Apple's own examples use it for charts and grids. Source: [MenuBarExtra](https://developer.apple.com/documentation/SwiftUI/MenuBarExtra).
- **VERIFIED.** If the user removes a menu-bar-only extra from the menu bar, the app quits automatically. Do not combine `MenuBarExtra` with other scenes in an app that should stay alive. Source: [MenuBarExtra init](https://developer.apple.com/documentation/swiftui/menubarextra/init(content:label:)).
- **VERIFIED.** For a menu-bar-only app, set `LSUIElement` to `true` in Info.plist to hide the Dock icon. Source: [MenuBarExtra](https://developer.apple.com/documentation/SwiftUI/MenuBarExtra).
- **VERIFIED (Apple HIG as quoted by a secondary source).** Apple's HIG says to show a menu rather than a popover unless the functionality is too complex for a menu. GoScope's usage view is complex enough to justify `.window`. Source: quoted in [SummonOS surface notes](https://summonos.vercel.app/docs/ux-surfaces/01-menu-bar/). Check the HIG directly before relying on it.

### Open and close behavior

- **VERIFIED.** `MenuBarExtra` has no `isPresented` binding. `isInserted` only shows or hides the icon. Source: [MenuBarExtra](https://developer.apple.com/documentation/SwiftUI/MenuBarExtra) (the initializers list only `isInserted`).
- **SECONDARY, not verified by Apple.** The `.window` style has no public close API, and `dismiss` does not close it. Source: [macos-menubar-swiftui skill notes](https://www.skillsdirectory.com/skills/aka-kika-macos-menubar-swiftui).
- **SECONDARY.** `MenuBarExtraAccess` (MIT, orchetect) adds `.menuBarExtraAccess(isPresented:)` and exposes the `NSStatusItem` and the popover `NSWindow`. Its README says Apple still provides no such API "as of Xcode 26." Source: [MenuBarExtraAccess](https://github.com/orchetect/MenuBarExtraAccess). Adding it is a new dependency, so it needs your approval first.
- **SECONDARY.** Clicks inside a `.sheet` in a `.window` extra have dismissed the popover in some SwiftUI versions. Source: [Stack Overflow, 2024](https://stackoverflow.com/questions/78835562/opening-a-sheet-inside-a-menubarextra). Unverified on macOS 26.
- **SECONDARY.** A `.onHover` bug in `List` inside a `.window` extra on macOS 26.0 was reported fixed in 26.1. Source: [Apple Developer Forums 802313](https://developer.apple.com/forums/thread/802313).

### Dashboard window

- **VERIFIED.** A `Window` scene shows one unique window. `WindowGroup` allows several. Source: WWDC22 (link above).
- **VERIFIED.** `openSettings` is available from macOS 14. Source: [openSettings](https://developer.apple.com/documentation/swiftui/environmentvalues/opensettings).
- **SECONDARY.** `openSettings` and `SettingsLink` do nothing from inside a `MenuBarExtra` on macOS 26 unless a live SwiftUI render tree exists. Workarounds reported: a hidden 1×1 window declared before the `Settings` scene, and switching the activation policy to `.regular` before opening. Sources: [steipete, 2025](https://steipete.me/posts/2025/showing-settings-from-macos-menu-bar-items), [Zachary Armstead, 2025](https://zacharmstead.com/posts/2025/showing-settings-from-macos-menu-bar-items). Both are blog posts, not Apple docs.
- **SECONDARY.** A window opened while the app has no Dock icon can open behind other apps. Switching to `.regular` before opening, then back to `.accessory`, is the usual fix. Same sources as above.

## 2. Sleep, suspension, and quit

- **VERIFIED.** `NSWorkspace.willSleepNotification` is posted before sleep. An observer can delay sleep for up to 30 seconds. `NSWorkspace.didWakeNotification` is posted after wake. Both must be registered on `NSWorkspace.shared.notificationCenter`, not on `NotificationCenter.default`. Sources: [willSleepNotification](https://developer.apple.com/documentation/appkit/nsworkspace/willsleepnotification), [didWakeNotification](https://developer.apple.com/documentation/appkit/nsworkspace/didwakenotification), [QA1340](https://developer.apple.com/library/archive/qa/qa1340/_index.html).
- **VERIFIED.** `NSWorkspace.screensDidSleepNotification` and `screensDidWakeNotification` are posted when the display sleeps. Source: [NSWorkspace](https://developer.apple.com/documentation/appkit/nsworkspace).
- **ASSUMPTION.** A `Timer` does not fire while the Mac is asleep. It fires late once the Mac wakes. Verify with a prototype that logs fire times across a sleep.
- **ASSUMPTION.** Quitting the app stops all in-process timers and network work. Nothing runs after quit unless a LaunchAgent is installed. Verify.
- **VERIFIED.** `ProcessInfo.beginActivity(options:reason:)` returns a token that keeps the activity alive until you call `endActivity`. Options include `.userInitiatedAllowingIdleSystemSleep` and `.automaticTerminationDisabled`. Sources: [beginActivity](https://developer.apple.com/documentation/foundation/processinfo/beginactivity(options:reason:)), [ActivityOptions](https://developer.apple.com/documentation/foundation/processinfo/activityoptions).
- **VERIFIED.** Hold the activity token strongly. If it is released, App Nap can resume. Source: [Prevent App Nap Programmatically](https://lapcatsoftware.com/articles/prevent-app-nap.html) (secondary, but it matches the Apple doc above).
- **VERIFIED.** App Nap reduces CPU and timer frequency for apps that are not foreground, not audible, and have no power assertions. Discretionary work should be marked `.background`. Sources: [Extend App Nap](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/AppNap.html) (archived 2016), [Prioritize Work at the App Level](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/PrioritizeWorkAtTheAppLevel.html).
- **VERIFIED.** Apple's guide says "don't rely on App Nap to get your app to fully idle." Timers and a `.window` extra's visible content keep the app out of App Nap. Source: [Extend App Nap](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/AppNap.html).

## 3. Scheduling the refresh targets (5 / 30 / 1440 minutes)

- **VERIFIED.** `NSBackgroundActivityScheduler` runs low-priority work when the system chooses. Its docs suggest it for "activities occurring in intervals of 10 minutes or more." `interval` is the average gap and `tolerance` is the allowed slack. `shouldDefer` tells the task to stop when conditions worsen. Sources: [NSBackgroundActivityScheduler](https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler), [shouldDefer](https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler/shoulddefer), [interval](https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler/interval).
- **VERIFIED.** The 10-minute guidance comes from the Apple docs. A 5-minute interval falls below it. Expect the system to run it late or skip beats.
- **VERIFIED (third-party measurement).** A 10-minute scheduler with 1-minute tolerance ran at intervals from about 5 to 16.5 minutes in one test. Source: [Eclectic Light, 2025](https://eclecticlight.co/2025/02/10/watch-your-background-in-app-background-tasks).
- **ASSUMPTION.** For the 5-minute target, use a plain `Timer` with a tolerance, which only runs while the app is alive and not napped, and accept drift. A hidden-but-resident app stays out of App Nap only if it holds a user-initiated activity token, which costs energy.
- **ASSUMPTION.** The 30-minute target fits `NSBackgroundActivityScheduler` with a large tolerance.
- **ASSUMPTION.** The 1440-minute (daily) target fits `NSBackgroundActivityScheduler` well. Run a catch-up check on wake and on launch if the last success is older than a day.
- **VERIFIED.** A repeating scheduler's first run is not anchored to the last successful refresh. Store the last-run time yourself. Source: [PureMouse ADR 0021](https://github.com/mblauberg/PureMouse/blob/main/docs/adr/0021-scheduled-update-check.md) (a project's own design note, not Apple).

## Assumptions to verify with a prototype

1. Whether `Timer` fire times slip across sleep and by how much.
2. Whether a menu-bar-only `.window` extra with a hidden window is App Napped after 30 minutes idle.
3. Whether a 5-minute `Timer` with 30-second tolerance stays on schedule with `.userInitiatedAllowingIdleSystemSleep` held.
4. Whether `openSettings` still needs the hidden-window workaround on macOS 26.x.
5. Whether `.window` extras can be closed from code without `MenuBarExtraAccess` on macOS 26.x.

## Open questions

- Is a new dependency (`MenuBarExtraAccess`) acceptable? Repo rules require asking first.
- Does GoScope need to refresh while the Mac is asleep? If not, the wake catch-up design is enough.
- Should the 5-minute refresh run only while the popover is open? That would cut the energy cost, but the menu bar value would go stale.

## Sources

- MenuBarExtra: https://developer.apple.com/documentation/SwiftUI/MenuBarExtra
- MenuBarExtraStyle / window: https://developer.apple.com/documentation/swiftui/menubarextrastyle , https://developer.apple.com/documentation/swiftui/menubarextrastyle/window
- openSettings: https://developer.apple.com/documentation/swiftui/environmentvalues/opensettings
- NSBackgroundActivityScheduler: https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler
- ProcessInfo activities: https://developer.apple.com/documentation/foundation/processinfo/beginactivity(options:reason:)
- NSWorkspace sleep/wake: https://developer.apple.com/documentation/appkit/nsworkspace/willsleepnotification , https://developer.apple.com/documentation/appkit/nsworkspace/didwakenotification
- Energy Efficiency Guide (archived): https://developer.apple.com/library/archive/documentation/Performance/Conceptual/power_efficiency_guidelines_osx/AppNap.html
- Secondary: steipete (https://steipete.me/posts/2025/showing-settings-from-macos-menu-bar-items), Zachary Armstead (https://zacharmstead.com/posts/2025/showing-settings-from-macos-menu-bar-items), MenuBarExtraAccess (https://github.com/orchetect/MenuBarExtraAccess), Eclectic Light (https://eclecticlight.co/2025/02/10/watch-your-background-in-app-background-tasks)
