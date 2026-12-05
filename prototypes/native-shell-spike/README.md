# Native shell spike

Throwaway native harness for issue **#25**. It answers one question: does the
architecture decided in ADR 0002, 0003, and 0004 actually work in a sandboxed,
ad-hoc-signed build? It is a primary source only. No production code.

Question and scope: see [#25](https://github.com/maniac23/goscope/issues/25).

## Run

```sh
./build.sh            # build and open the menu bar item
./build.sh --no-open  # build only
./build.sh --install  # build and copy to /Applications (login-item test)
```

The app has no Dock icon (`LSUIElement`). Look for **GS** in the menu bar.
It uses the permanent bundle id `io.github.maniac23.goscope`, so the sandbox
container and Keychain paths are the real ones. The Keychain value is always a
fake `spike-test-secret-…`; it is never a real API key.

## What the harness can drive

- Status item + custom `NSPanel`: open, close, placement under the status item,
  keyboard focus, and close when the panel resigns key (click outside).
- Dashboard window: switch activation policy to `.regular`, open the window,
  close it, and return to `.accessory`.
- `NSBackgroundActivityScheduler` with a 20-second interval, plus launch and wake
  catch-up. Real sleep/wake and real login launch are not simulated by the app.
- `SMAppService.mainApp` status, register, unregister, and the Login Items
  settings pane.
- Keychain generic-password write/read/delete, file-based and data-protection.
- SwiftData `ModelConfiguration("GoScope")` write/read and container path.
- Sandbox and bundle identity readout.

The same checks are available without the UI:

```sh
"GoScope Native Spike.app/Contents/MacOS/GoScopeNativeSpike" --self-test
"GoScope Native Spike.app/Contents/MacOS/GoScopeNativeSpike" --login-register
```

## Findings

Run on 2026-12-05 on macOS 27.2.1 (Xcode 27.2, Swift 6.4.2), arm64, with no
Developer ID identity available. The build is ad-hoc signed and sandboxed.

### Build, signature, and sandbox

`./build.sh --no-open` succeeded. `codesign -dv` reported
`Identifier=io.github.maniac23.goscope`, `flags=0x2(adhoc)`, `Signature=adhoc`,
`TeamIdentifier=not set`; `codesign --verify` passed. Entitlements were
`com.apple.security.app-sandbox` and `com.apple.security.network.client`.

The app launched from a normal folder and from `/Applications`. It was sandboxed:
`NSHomeDirectory()` was
`/Users/maniac/Library/Containers/io.github.maniac23.goscope/Data`,
`APP_SANDBOX_CONTAINER_ID` was `io.github.maniac23.goscope`, and Application
Support was
`/Users/maniac/Library/Containers/io.github.maniac23.goscope/Data/Library/Application Support`.

### Status item and panel

The `NSStatusItem` showed **GS** and opened the custom `NSPanel` on click. The
panel became key (`isKey=true`, `appActive=true`) and stayed key after 400 ms.
A text field in the panel received keyboard input (`focus-test-123`). Closing
with the in-panel button and clicking another app both worked; the latter logged
`panel resigned key` and `panel closed (resigned key / click outside)`.

Placement used the status button's screen rect:
`statusRect=(999.0, 954.5, 38.0, 22.0)`, `visibleFrame=(0.0, 85.0, 1512.0,
864.0)`, `panelFrame=(788.0, 241.0, 460.0, 700.0)`. The panel sat 4 pt below the
status item and clamped to the visible frame. When the status item moved 28 pt
during the run, placement followed it (`statusRect=(1027.0, ...)`,
`panelFrame=(816.0, ...)`).

### Dashboard and activation policy

Opening the dashboard switched `.accessory` to `.regular`, created and fronted
`GoScope Dashboard (Spike)`, and was `appActive=true isKey=true` immediately and
after 500 ms. Closing the dashboard returned the policy to `.accessory`; after
200 ms the app was `appActive=false` and the panel was hidden. The round trip is
repeatable.

### Background scheduler and catch-up

`NSBackgroundActivityScheduler(identifier:
"io.github.maniac23.goscope.spike.refresh")` with a 20 s interval, 5 s
tolerance, repeats, and utility QoS fired at gaps of 16.5 s, 16.6 s, and 16.6 s
while active. It fires within the tolerance, not strictly every 20 s. Stop
invalidated the scheduler. The manual handler and the simulated wake
(`NSWorkspace.didWakeNotification`) and stale-launch catch-up all ran; catch-up
skipped a fresh timestamp and refreshed when the timestamp was missing or older
than 60 s.

Real sleep/wake and a real login launch were not exercised; those remain
unproven by this spike.

### Login item (`SMAppService.mainApp`)

Registration from the build folder changed `status=notFound raw=3` to
`enabled raw=1` after about 1.5 s, with no error and **no `.requiresApproval`**.
`unregister()` returned `notRegistered raw=0`. Re-registering worked.

`sfltool dumpbtm` showed the record as a sandboxed `app (0x2)` with
`Disposition: [enabled, allowed, notified] (0xb)` and identifier
`2.io.github.maniac23.goscope`. After unregister the record remained but became
`[disabled, allowed, notified] (0xa)`; re-registering made it enabled again.

Registration survived an in-place rebuild. Moving the bundle from the build
folder to `/Applications` and registering there worked; moving it back while
registered, then relaunching, kept `status=enabled` and updated the BTM URL to
the new path on the next launch. The BTM identifier stayed
`2.io.github.maniac23.goscope`; only the recorded URL changed.

System Settings showed the app under **Open at login** with no per-item toggle,
only Add/Remove. Removing the row deleted the BTM record. `.requiresApproval`
was never observed for a `mainApp` login item on this OS; it appears to be
reserved for background agents/daemons or user-disabled background items.

### Keychain

The file-based generic-password item (`service=io.github.maniac23.goscope`,
`account=opencode-go-api-key`) wrote with `errSecSuccess` and read back the fake
54-byte secret (`sha256 c302c6ebce69…`). The data-protection keychain failed on
write with `A required entitlement is not present. (-34018)` and on read with
`-25300` (item not found). This directly confirms ADR 0003's premise.

Prompt behaviour after a rebuild was not consistent. One first read after a
rebuild paused for 18.0 s and then succeeded; no Keychain prompt was captured,
and a subsequent read was instant. After another rebuild, the first read
succeeded in 54 ms with no prompt, and a CLI read from the same bundle was also
instant. The item was readable from both the build folder and `/Applications`.
The honest finding is: **no repeatable prompt after rebuild was observed**, but
the single 18 s pause means the prompt path is not fully explained. Treat
"repeated prompts after rebuild" as an unconfirmed risk, not as disproven.

The fake item was deleted at the end (`--keychain-delete-file`, `errSecSuccess`);
`--keychain-delete-dp` also returned `-34018` (no entitlement). No
data-protection item was ever created.

### SwiftData

`ModelConfiguration("GoScope")` opened successfully. The store landed at
`/Users/maniac/Library/Containers/io.github.maniac23.goscope/Data/Library/Application Support/GoScope.store`
with `GoScope.store`, `-shm`, and `-wal` beside it. A `SpikeRecord` insert/save
and fetch returned one row. This confirms ADR 0004's store name and container
location.

### ADR impact

ADR 0002, 0003, and 0004 were confirmed on the points this spike could exercise.
No contradiction required an ADR change. Two results should be carried into the
spec as open risks: `.requiresApproval` was not reachable for `mainApp` on this
OS, and Keychain prompt behaviour after a rebuild was not repeatable.

## Limits

- The harness is regular AppKit with system colours. It is not the design.
- Real sleep/wake and a real login launch were not exercised.
- `.requiresApproval` was not observed; the spike cannot prove whether a
  different OS state would produce it.
- The Keychain prompt result is observational only; the 18 s outlier was not
  reproduced.
- The spike used the real bundle id, so running it created
  `~/Library/Containers/io.github.maniac23.goscope` and wrote a fake
  generic-password item under the real service/account. Both were removed after
  the run; they were not production data.
