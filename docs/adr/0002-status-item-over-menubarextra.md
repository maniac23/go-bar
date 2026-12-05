# 0002 — Menu bar popover on an AppKit status item, no MenuBarExtra helper

GoScope owns its menu bar icon and popover with an `NSStatusItem` and a custom `NSPanel`, rather than SwiftUI's `MenuBarExtra`. SwiftUI's `MenuBarExtra` has no public API to open or close the popover from code, so the only alternative was a third-party helper such as MenuBarExtraAccess. We chose AppKit directly to get full control over open and close and to add no dependency, accepting more AppKit code in exchange.
