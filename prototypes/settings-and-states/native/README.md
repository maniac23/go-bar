# Settings and application states — native validation

Throwaway SwiftUI harness for GoBar issue **#15**. The HTML prototype at `../index.html` shows the visual states; this small app checks the native behaviours that HTML cannot.

## Run

```sh
./build.sh
```

Builds `GoBar Settings Native.app` in this folder and opens it. Pass `--no-open` to build without launching.

Requires Xcode command-line tools with SwiftUI (macOS 14+). The app is ad-hoc signed and unsigned for distribution.

## What to check

- **⌘,** opens the one Settings window. The toolbar tabs keep their pane.
- **Connection:** Add Key / Replace Key reveals a `SecureField`. Return submits, Escape cancels. A failed check keeps the field and saves nothing. After saving, only the last four characters are shown.
- **Launcher:** switch between Connected, Key rejected (401), Can’t read usage (403), Offline, and Not connected. The Settings window follows the model.
- **General:** Appearance switches System / Light / Dark. The window updates immediately; the status item is not in this harness.
- **Data:** history-paused state shows the 429 row and Retry. No CSV is claimed.
- **Destructive alert:** Escape cancels and leaves the connection unchanged. Confirming removes the key and local history from memory. Return did not activate a default button in this harness; see Native findings.
- **401 / 403 / Offline:** the status row names the condition and offers the right recovery. Only 401 is red; 403 is orange.

## Sample keys

- Any non-empty key connects.
- A key containing `bad` returns 401.
- A key containing `forbidden` returns 403.

## Limits

- State is in memory. No Keychain, SwiftData, networking, or status item.
- The harness is a regular app with a Dock icon so the Settings scene and app menu are reachable. The real app is a menu-bar accessory.
- System colours are used here for behaviour; the production palette is in `DESIGN.md`.
- Built with Swift 6.4 / Xcode 27.2. This is a prototype, not production code.

## Native findings

Built and driven on macOS 27.2.1 with Xcode 27.2 / Swift 6.4.2.

- **Toolbar tabs work.** Connection, General, Data, and About render and switch; pane content matches the HTML prototype.
- **Window title follows the selected tab** ("Connection", "General", "Data", "About"). Production should set the window title to "Settings" explicitly.
- **Accessibility names are missing.** The primary action, Add/Cancel, the destructive action, and the three appearance options expose no accessible name in the Accessibility tree. Add explicit `.accessibilityLabel` / `Picker` labels in production.
- **Return has no default action in the destructive alert.** Escape cancels safely. Add `.keyboardShortcut(.defaultAction)` to Cancel (or the production equivalent) if Return should cancel.
- **Screenshots were unavailable** because the session lacks Screen Recording permission. Findings come from the Accessibility tree and source.
- **Activation is still unvalidated.** The harness is a regular app; the real app is a menu-bar accessory. Opening Settings from the status item, activation-policy switching, and popover dismissal still need a production-target check.
