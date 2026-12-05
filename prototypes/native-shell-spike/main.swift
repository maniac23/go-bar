import AppKit
import CryptoKit
import Foundation
import Security
import ServiceManagement
import SwiftData

// GoScope native shell spike for issue #25.
//
// This is throwaway code. It answers one question: does the architecture in
// ADR 0002, 0003, and 0004 actually work in a sandboxed, ad-hoc-signed build?
// It deliberately has no production structure, tests, error recovery, or design
// system. Findings are recorded on the issue and in README.md.

// MARK: - Identity constants

let keychainService = "io.github.maniac23.goscope"
let keychainAccount = "opencode-go-api-key"
let schedulerIdentifier = "io.github.maniac23.goscope.spike.refresh"
let lastRefreshDefaultsKey = "spike.lastRefresh"
let launchCatchUpThreshold: TimeInterval = 60

// MARK: - Logging

final class SpikeLog {
    let url: URL
    private let formatter: DateFormatter

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = support.appendingPathComponent("GoScopeSpike", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appendingPathComponent("spike.log")
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
    }

    @discardableResult
    func write(_ message: String) -> String {
        let line = "[\(formatter.string(from: Date()))] \(message)"
        print(line)
        fflush(stdout)
        if let data = (line + "\n").data(using: .utf8) {
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        }
        return line
    }
}

// MARK: - SwiftData model

@Model
final class SpikeRecord {
    var createdAt: Date

    init(createdAt: Date) {
        self.createdAt = createdAt
    }
}

// MARK: - Small formatting helpers

func activationPolicyName(_ policy: NSApplication.ActivationPolicy) -> String {
    switch policy {
    case .regular: return "regular"
    case .accessory: return "accessory"
    case .prohibited: return "prohibited"
    @unknown default: return "unknown(\(policy.rawValue))"
    }
}

func loginStatusName(_ status: SMAppService.Status) -> String {
    switch status {
    case .notRegistered: return "notRegistered"
    case .enabled: return "enabled"
    case .requiresApproval: return "requiresApproval"
    case .notFound: return "notFound"
    @unknown default: return "unknown(\(status.rawValue))"
    }
}

func secStatusName(_ status: OSStatus) -> String {
    if status == errSecSuccess { return "errSecSuccess (0)" }
    let message = SecCopyErrorMessageString(status, nil) as String? ?? "no message"
    return "\(message) (\(status))"
}

func ageDescription(_ age: TimeInterval) -> String {
    guard age.isFinite else { return "never" }
    if age < 120 { return String(format: "%.1fs", age) }
    return String(format: "%.1f min", age / 60)
}

func fingerprint(_ data: Data) -> String {
    let digest = SHA256.hash(data: data)
    return digest.prefix(6).map { String(format: "%02x", $0) }.joined()
}

// MARK: - App delegate

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate {
    let log = SpikeLog()

    var statusItem: NSStatusItem!
    var panel: SpikePanel!
    var dashboardWindow: NSWindow?

    var focusField: NSTextField?
    var logView: NSTextView?

    var panelStatusLabel: NSTextField!
    var schedulerStatusLabel: NSTextField!
    var loginStatusLabel: NSTextField!
    var keychainStatusLabel: NSTextField!
    var dataStatusLabel: NSTextField!

    var scheduler: NSBackgroundActivityScheduler?
    var schedulerActive = false
    var lastScheduledFire: Date?
    var lastPanelClose = Date.distantPast
    var panelOpenCount = 0
    var didLogDeferredActivation = false

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildStatusItem()
        buildPanel()
        buildMainMenu()
        observeWorkspace()
        record("app launched")
        record("bundle path: \(Bundle.main.bundlePath)")
        record("bundle id: \(Bundle.main.bundleIdentifier ?? "nil")")
        record("activation policy: \(activationPolicyName(NSApp.activationPolicy()))")
        recordEnvironment()
        record("login item: \(loginStatusText())")
        performLaunchCatchUp()

        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.record("auto-showing panel from --show-panel")
                self?.showPanel()
            }
        }
        if CommandLine.arguments.contains("--open-dashboard") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
                self?.record("auto-opening dashboard from --open-dashboard")
                self?.openDashboard()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        record("app terminating; invalidating scheduler")
        scheduler?.invalidate()
    }

    @discardableResult
    func record(_ message: String) -> String {
        let line = log.write(message)
        if let logView, let storage = logView.textStorage {
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 9, weight: .regular),
                .foregroundColor: NSColor.labelColor
            ]
            storage.append(NSAttributedString(string: line + "\n", attributes: attributes))
            logView.scrollToEndOfDocument(nil)
        }
        return line
    }

    func recordEnvironment() {
        let environment = ProcessInfo.processInfo.environment
        record("NSHomeDirectory(): \(NSHomeDirectory())")
        record("APP_SANDBOX_CONTAINER_ID: \(environment["APP_SANDBOX_CONTAINER_ID"] ?? "nil")")
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        record("Application Support: \(support?.path ?? "nil")")
        let container = FileManager.default.homeDirectoryForCurrentUser
        record("homeDirectoryForCurrentUser: \(container.path)")
    }

    // MARK: Status item and panel

    func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else {
            record("ERROR: status item has no button")
            return
        }
        button.title = "GS"
        button.toolTip = "GoScope Native Spike"
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        record("status item created: \(String(describing: statusItem))")
    }

    final class SpikePanel: NSPanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
    }

    func buildPanel() {
        let panel = SpikePanel(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 700),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.delegate = self
        panel.contentView = buildPanelContent()
        panel.contentView?.wantsLayer = true
        panel.contentView?.layer?.cornerRadius = 12
        panel.contentView?.layer?.masksToBounds = true
        self.panel = panel
        record("panel created: frame=\(panel.frame) canBecomeKey=\(panel.canBecomeKey) level=\(panel.level.rawValue)")
    }

    func label(_ text: String, size: CGFloat = 11, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.lineBreakMode = .byWordWrapping
        field.maximumNumberOfLines = 0
        field.preferredMaxLayoutWidth = 426
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func sectionTitle(_ text: String) -> NSTextField {
        label(text.uppercased(), size: 9, weight: .semibold, color: .tertiaryLabelColor)
    }

    func button(_ title: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.font = .systemFont(ofSize: 11)
        return button
    }

    func horizontalRow(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        return stack
    }

    func buildPanelContent() -> NSView {
        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active

        let content = NSStackView()
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 7
        content.translatesAutoresizingMaskIntoConstraints = false

        effect.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -14),
            content.topAnchor.constraint(equalTo: effect.topAnchor, constant: 14),
            content.bottomAnchor.constraint(lessThanOrEqualTo: effect.bottomAnchor, constant: -14)
        ])

        content.addArrangedSubview(label("GoScope Native Spike", size: 15, weight: .semibold))
        content.addArrangedSubview(label("Throwaway validation for issue #25. Not production code.", size: 10, color: .secondaryLabelColor))

        content.addArrangedSubview(sectionTitle("Status item and panel"))
        panelStatusLabel = label("panel: closed", size: 10, color: .secondaryLabelColor)
        content.addArrangedSubview(panelStatusLabel)
        content.addArrangedSubview(horizontalRow([
            button("Toggle Panel", #selector(togglePanelAction)),
            button("Open Dashboard", #selector(openDashboardAction)),
            button("Close Panel", #selector(closePanelAction))
        ]))
        let focusField = NSTextField()
        focusField.placeholderString = "Type here to test keyboard focus"
        focusField.font = .systemFont(ofSize: 11)
        focusField.delegate = self
        focusField.translatesAutoresizingMaskIntoConstraints = false
        focusField.widthAnchor.constraint(equalToConstant: 426).isActive = true
        self.focusField = focusField
        content.addArrangedSubview(focusField)

        content.addArrangedSubview(sectionTitle("Background scheduler"))
        schedulerStatusLabel = label("scheduler: idle", size: 10, color: .secondaryLabelColor)
        content.addArrangedSubview(schedulerStatusLabel)
        content.addArrangedSubview(horizontalRow([
            button("Start 20 s", #selector(startScheduleAction)),
            button("Stop", #selector(stopScheduleAction)),
            button("Fire handler", #selector(fireHandlerAction)),
            button("Simulate wake", #selector(simulateWakeAction))
        ]))
        content.addArrangedSubview(horizontalRow([
            button("Simulate stale launch", #selector(simulateStaleLaunchAction)),
            button("Reset last refresh", #selector(resetLastRefreshAction))
        ]))

        content.addArrangedSubview(sectionTitle("Login item (SMAppService.mainApp)"))
        loginStatusLabel = label("status: unknown", size: 10, color: .secondaryLabelColor)
        content.addArrangedSubview(loginStatusLabel)
        content.addArrangedSubview(horizontalRow([
            button("Refresh status", #selector(refreshLoginStatusAction)),
            button("Register", #selector(registerLoginAction)),
            button("Unregister", #selector(unregisterLoginAction)),
            button("Open Login Items", #selector(openLoginItemsAction))
        ]))

        content.addArrangedSubview(sectionTitle("Keychain (generic password)"))
        keychainStatusLabel = label("keychain: idle · \(keychainService) / \(keychainAccount)", size: 10, color: .secondaryLabelColor)
        keychainStatusLabel.lineBreakMode = .byTruncatingMiddle
        content.addArrangedSubview(keychainStatusLabel)
        content.addArrangedSubview(horizontalRow([
            button("Write file", #selector(writeFileKeychainAction)),
            button("Read file", #selector(readFileKeychainAction)),
            button("Delete file", #selector(deleteFileKeychainAction))
        ]))
        content.addArrangedSubview(horizontalRow([
            button("Write DP", #selector(writeDPKeychainAction)),
            button("Read DP", #selector(readDPKeychainAction)),
            button("Delete DP", #selector(deleteDPKeychainAction))
        ]))

        content.addArrangedSubview(sectionTitle("SwiftData container"))
        dataStatusLabel = label("data: idle", size: 10, color: .secondaryLabelColor)
        dataStatusLabel.lineBreakMode = .byTruncatingMiddle
        content.addArrangedSubview(dataStatusLabel)
        content.addArrangedSubview(horizontalRow([
            button("Write + read", #selector(writeDataAction)),
            button("Show path", #selector(showDataPathAction)),
            button("Reveal in Finder", #selector(revealDataAction))
        ]))

        content.addArrangedSubview(sectionTitle("Log"))
        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        scroll.widthAnchor.constraint(equalToConstant: 426).isActive = true
        scroll.heightAnchor.constraint(equalToConstant: 120).isActive = true
        let textView = NSTextView(frame: scroll.contentView.bounds)
        textView.isEditable = false
        textView.isSelectable = true
        textView.font = .monospacedSystemFont(ofSize: 9, weight: .regular)
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        scroll.documentView = textView
        self.logView = textView
        content.addArrangedSubview(scroll)
        content.addArrangedSubview(horizontalRow([
            button("Reveal log", #selector(revealLogAction)),
            button("Copy log path", #selector(copyLogPathAction)),
            button("Quit", #selector(quitAction))
        ]))

        return effect
    }

    func buildMainMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Quit GoScope Native Spike", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        NSApp.mainMenu = menu
    }

    func updatePanelStatus() {
        guard let panelStatusLabel else { return }
        let key = panel.isKeyWindow ? "yes" : "no"
        let visible = panel.isVisible ? "open" : "closed"
        panelStatusLabel.stringValue = "panel: \(visible) · key: \(key) · app active: \(NSApp.isActive ? "yes" : "no") · policy: \(activationPolicyName(NSApp.activationPolicy())) · opens: \(panelOpenCount)"
    }

    func updateSchedulerStatus() {
        guard let schedulerStatusLabel else { return }
        let fire = lastScheduledFire.map { DateFormatter.localizedString(from: $0, dateStyle: .none, timeStyle: .medium) } ?? "never"
        let deferring = scheduler?.shouldDefer == true ? "yes" : "no"
        schedulerStatusLabel.stringValue = "scheduler: \(schedulerActive ? "active" : "idle") · shouldDefer: \(deferring) · last fire: \(fire)"
    }

    @objc func statusItemClicked(_ sender: Any?) {
        record("status item clicked")
        togglePanel()
    }

    @objc func togglePanelAction() {
        togglePanel()
    }

    func togglePanel() {
        if panel.isVisible {
            closePanel(reason: "toggle")
            return
        }
        if Date().timeIntervalSince(lastPanelClose) < 0.25 {
            record("panel reopen suppressed: closed \(String(format: "%.0f", Date().timeIntervalSince(lastPanelClose) * 1000)) ms ago")
            return
        }
        showPanel()
    }

    func showPanel() {
        positionPanel()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if let focusField {
            panel.makeFirstResponder(focusField)
        }
        panelOpenCount += 1
        updatePanelStatus()
        record("panel open #\(panelOpenCount): frame=\(panel.frame) isKey=\(panel.isKeyWindow) appActive=\(NSApp.isActive) firstResponder=\(String(describing: panel.firstResponder))")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self else { return }
            self.updatePanelStatus()
            self.record("panel after 400 ms: isKey=\(self.panel.isKeyWindow) appActive=\(NSApp.isActive) firstResponder=\(String(describing: self.panel.firstResponder))")
        }
    }

    @objc func closePanelAction() {
        closePanel(reason: "button")
    }

    func closePanel(reason: String) {
        guard panel.isVisible else {
            record("close panel (\(reason)): already closed")
            return
        }
        panel.orderOut(nil)
        lastPanelClose = Date()
        updatePanelStatus()
        record("panel closed (\(reason)): isKey=\(panel.isKeyWindow) appActive=\(NSApp.isActive)")
    }

    func positionPanel() {
        guard let button = statusItem.button, let buttonWindow = button.window else {
            record("position: no status button window; centering")
            panel.center()
            return
        }
        let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = buttonWindow.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        let size = panel.frame.size
        var x = buttonRect.midX - size.width / 2
        var y = buttonRect.minY - size.height - 4
        if y < visible.minY + 8 {
            y = buttonRect.maxY + 4
        }
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        panel.setFrameOrigin(NSPoint(x: x, y: y))
        record("position: statusRect=\(buttonRect) visibleFrame=\(visible) panelFrame=\(panel.frame)")
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === panel {
            record("panel resigned key")
            if panel.isVisible {
                closePanel(reason: "resigned key / click outside")
            }
        }
        if window === dashboardWindow {
            record("dashboard resigned key")
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === dashboardWindow else { return }
        record("dashboard closing")
        NSApp.setActivationPolicy(.accessory)
        dashboardWindow = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self else { return }
            self.record("after dashboard close: policy=\(activationPolicyName(NSApp.activationPolicy())) appActive=\(NSApp.isActive)")
            self.updatePanelStatus()
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField, field === focusField else { return }
        record("keyboard focus received text: \"\(field.stringValue)\"")
        updatePanelStatus()
    }

    // MARK: Dashboard and activation policy

    @objc func openDashboardAction() {
        openDashboard()
    }

    func openDashboard() {
        closePanel(reason: "opening dashboard")
        let before = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.regular)
        let after = NSApp.activationPolicy()
        NSApp.activate(ignoringOtherApps: true)
        if dashboardWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 360),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "GoScope Dashboard (Spike)"
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentView = buildDashboardContent()
            window.center()
            dashboardWindow = window
            record("dashboard window created")
        }
        dashboardWindow?.makeKeyAndOrderFront(nil)
        record("dashboard open: policy \(activationPolicyName(before)) -> \(activationPolicyName(after)); appActive=\(NSApp.isActive) isKey=\(dashboardWindow?.isKeyWindow ?? false)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            self.record("dashboard after 500 ms: policy=\(activationPolicyName(NSApp.activationPolicy())) appActive=\(NSApp.isActive) isKey=\(self.dashboardWindow?.isKeyWindow ?? false)")
        }
    }

    func buildDashboardContent() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 560, height: 360))
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 20)
        ])
        stack.addArrangedSubview(label("GoScope Dashboard", size: 20, weight: .semibold))
        stack.addArrangedSubview(label("This window exists only to test switching from accessory to regular activation and back.", size: 12, color: .secondaryLabelColor))
        stack.addArrangedSubview(label("While this window is open the app has a Dock icon and a main menu. Closing it returns the app to accessory mode and removes both.", size: 12, color: .secondaryLabelColor))
        let button = NSButton(title: "Close and return to accessory", target: self, action: #selector(closeDashboardAction))
        button.bezelStyle = .rounded
        stack.addArrangedSubview(button)
        return view
    }

    @objc func closeDashboardAction() {
        dashboardWindow?.close()
    }

    // MARK: Background scheduling

    @objc func startScheduleAction() {
        startSchedule()
    }

    func startSchedule() {
        stopSchedule(recordIt: false)
        let scheduler = NSBackgroundActivityScheduler(identifier: schedulerIdentifier)
        scheduler.interval = 20
        scheduler.tolerance = 5
        scheduler.repeats = true
        scheduler.qualityOfService = .utility
        self.scheduler = scheduler
        schedulerActive = true
        scheduler.schedule { [weak self] completion in
            DispatchQueue.main.async {
                self?.scheduledFire(completion: completion)
            }
        }
        updateSchedulerStatus()
        record("scheduler started: id=\(schedulerIdentifier) interval=20 tolerance=5 repeats=true")
    }

    @objc func stopScheduleAction() {
        stopSchedule(recordIt: true)
    }

    func stopSchedule(recordIt: Bool) {
        if let scheduler {
            scheduler.invalidate()
            if recordIt { record("scheduler invalidated") }
        }
        scheduler = nil
        schedulerActive = false
        updateSchedulerStatus()
    }

    @objc func fireHandlerAction() {
        record("firing scheduler handler by hand (no OS scheduler involved)")
        scheduledFire { result in
            self.record("manual handler completion: \(result == .finished ? "finished" : "deferred")")
        }
    }

    func scheduledFire(completion: @escaping (NSBackgroundActivityScheduler.Result) -> Void) {
        let now = Date()
        let gap = lastScheduledFire.map { now.timeIntervalSince($0) } ?? -1
        lastScheduledFire = now
        UserDefaults.standard.set(now, forKey: lastRefreshDefaultsKey)
        updateSchedulerStatus()
        record("scheduler handler fired: gap=\(gap >= 0 ? String(format: "%.1f s", gap) : "first") shouldDefer=\(scheduler?.shouldDefer == true) active=\(schedulerActive)")
        completion(.finished)
    }

    @objc func simulateWakeAction() {
        record("posting NSWorkspace.didWakeNotification (simulated; the Mac did not sleep)")
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
    }

    @objc func simulateStaleLaunchAction() {
        let stale = Date().addingTimeInterval(-3600)
        UserDefaults.standard.set(stale, forKey: lastRefreshDefaultsKey)
        record("set last refresh to 1 hour ago")
        performLaunchCatchUp()
    }

    @objc func resetLastRefreshAction() {
        UserDefaults.standard.removeObject(forKey: lastRefreshDefaultsKey)
        record("removed last refresh timestamp")
        updateSchedulerStatus()
    }

    func observeWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(workspaceWillSleep(_:)), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(workspaceDidWake(_:)), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(screensDidWake(_:)), name: NSWorkspace.screensDidWakeNotification, object: nil)
        record("observing NSWorkspace sleep/wake notifications")
    }

    @objc func workspaceWillSleep(_ notification: Notification) {
        record("workspace willSleep notification")
    }

    @objc func workspaceDidWake(_ notification: Notification) {
        record("workspace didWake notification")
        performWakeCatchUp(source: "wake")
    }

    @objc func screensDidWake(_ notification: Notification) {
        record("workspace screensDidWake notification")
    }

    func performLaunchCatchUp() {
        let last = UserDefaults.standard.object(forKey: lastRefreshDefaultsKey) as? Date
        let age = last.map { Date().timeIntervalSince($0) } ?? .infinity
        if age > launchCatchUpThreshold {
            record("launch catch-up: last refresh \(ageDescription(age)) ago, threshold \(Int(launchCatchUpThreshold)) s; running refresh")
            finishRefresh(source: "launch catch-up")
        } else {
            record("launch catch-up: last refresh \(ageDescription(age)) ago; fresh, skipped")
        }
    }

    func performWakeCatchUp(source: String) {
        let last = UserDefaults.standard.object(forKey: lastRefreshDefaultsKey) as? Date
        let age = last.map { Date().timeIntervalSince($0) } ?? .infinity
        if age > launchCatchUpThreshold {
            record("\(source) catch-up: last refresh \(ageDescription(age)) ago; running refresh")
            finishRefresh(source: "\(source) catch-up")
        } else {
            record("\(source) catch-up: last refresh \(ageDescription(age)) ago; fresh, skipped")
        }
    }

    func finishRefresh(source: String) {
        let now = Date()
        lastScheduledFire = now
        UserDefaults.standard.set(now, forKey: lastRefreshDefaultsKey)
        record("refresh completed (\(source)); last refresh stored")
        updateSchedulerStatus()
    }

    // MARK: Login item

    func loginStatusText() -> String {
        let service = SMAppService.mainApp
        return "status=\(loginStatusName(service.status)) raw=\(service.status.rawValue)"
    }

    @objc func refreshLoginStatusAction() {
        refreshLoginStatus()
    }

    func refreshLoginStatus() {
        let text = loginStatusText()
        loginStatusLabel?.stringValue = "SMAppService.mainApp \(text)"
        record("login item \(text)")
    }

    @objc func registerLoginAction() {
        registerLogin()
    }

    func registerLogin() {
        record("login item register(): starting; \(loginStatusText())")
        do {
            try SMAppService.mainApp.register()
            record("login item register(): returned without error")
        } catch {
            let nsError = error as NSError
            record("login item register(): threw \(nsError.domain) code \(nsError.code): \(nsError.localizedDescription)")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.refreshLoginStatus()
        }
    }

    @objc func unregisterLoginAction() {
        unregisterLogin()
    }

    func unregisterLogin() {
        record("login item unregister(): starting; \(loginStatusText())")
        do {
            try SMAppService.mainApp.unregister()
            record("login item unregister(): returned without error")
        } catch {
            let nsError = error as NSError
            record("login item unregister(): threw \(nsError.domain) code \(nsError.code): \(nsError.localizedDescription)")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.refreshLoginStatus()
        }
    }

    @objc func openLoginItemsAction() {
        record("opening System Settings > Login Items")
        SMAppService.openSystemSettingsLoginItems()
    }

    // MARK: Keychain

    func keychainQuery(dataProtection: Bool, includeData: Bool) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        if dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        if includeData {
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
        }
        return query
    }

    func keychainWrite(dataProtection: Bool) {
        let label = dataProtection ? "data-protection" : "file-based"
        let secret = "spike-test-secret-\(UUID().uuidString)"
        var query = keychainQuery(dataProtection: dataProtection, includeData: false)
        query[kSecValueData as String] = secret.data(using: .utf8)!
        if dataProtection {
            query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        }
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        let text = "\(label) write: \(secStatusName(status)) · value is a fake spike secret"
        keychainStatusLabel?.stringValue = text
        record("keychain \(text)")
    }

    func keychainRead(dataProtection: Bool) {
        let label = dataProtection ? "data-protection" : "file-based"
        keychainStatusLabel?.stringValue = "\(label) read: waiting for Keychain…"
        record("keychain \(label) read: requesting item; a Keychain prompt may appear")
        let query = keychainQuery(dataProtection: dataProtection, includeData: true)
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            let text = "\(label) read: ok · \(data.count) bytes · sha256 \(fingerprint(data))"
            keychainStatusLabel?.stringValue = text
            record("keychain \(text)")
        } else {
            let text = "\(label) read: \(secStatusName(status))"
            keychainStatusLabel?.stringValue = text
            record("keychain \(text)")
        }
    }

    func keychainDelete(dataProtection: Bool) {
        let label = dataProtection ? "data-protection" : "file-based"
        let status = SecItemDelete(keychainQuery(dataProtection: dataProtection, includeData: false) as CFDictionary)
        let text = "\(label) delete: \(secStatusName(status))"
        keychainStatusLabel?.stringValue = text
        record("keychain \(text)")
    }

    @objc func writeFileKeychainAction() { keychainWrite(dataProtection: false) }
    @objc func readFileKeychainAction() { keychainRead(dataProtection: false) }
    @objc func deleteFileKeychainAction() { keychainDelete(dataProtection: false) }
    @objc func writeDPKeychainAction() { keychainWrite(dataProtection: true) }
    @objc func readDPKeychainAction() { keychainRead(dataProtection: true) }
    @objc func deleteDPKeychainAction() { keychainDelete(dataProtection: true) }

    // MARK: SwiftData

    func makeDataContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration("GoScope")
        return try ModelContainer(for: SpikeRecord.self, configurations: configuration)
    }

    func writeData() {
        do {
            let container = try makeDataContainer()
            let context = ModelContext(container)
            context.insert(SpikeRecord(createdAt: Date()))
            try context.save()
            let count = try context.fetch(FetchDescriptor<SpikeRecord>()).count
            let urls = container.configurations.map(\.url.path).joined(separator: ", ")
            let text = "store: \(urls) · rows: \(count)"
            dataStatusLabel?.stringValue = text
            record("swiftdata write+read: \(text)")
        } catch {
            let nsError = error as NSError
            let text = "error \(nsError.domain) \(nsError.code): \(nsError.localizedDescription)"
            dataStatusLabel?.stringValue = text
            record("swiftdata write+read: \(text)")
        }
    }

    func showDataPath() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let expected = support?.appendingPathComponent("GoScope.store").path ?? "nil"
        let text = "Application Support: \(support?.path ?? "nil") · expected GoScope.store: \(expected)"
        dataStatusLabel?.stringValue = text
        record("swiftdata path: \(text)")
    }

    @objc func writeDataAction() { writeData() }
    @objc func showDataPathAction() { showDataPath() }

    @objc func revealDataAction() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        if let support {
            NSWorkspace.shared.activateFileViewerSelecting([support])
            record("revealed Application Support in Finder: \(support.path)")
        }
    }

    // MARK: Misc actions

    @objc func revealLogAction() {
        NSWorkspace.shared.activateFileViewerSelecting([log.url])
        record("revealed log in Finder: \(log.url.path)")
    }

    @objc func copyLogPathAction() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(log.url.path, forType: .string)
        record("copied log path to clipboard: \(log.url.path)")
    }

    @objc func quitAction() {
        NSApp.terminate(nil)
    }
}

// MARK: - Command-line self-test

struct SpikeSelfTest {
    let log = SpikeLog()

    func run(_ arguments: [String]) {
        log.write("self-test start")
        log.write("bundle path: \(Bundle.main.bundlePath)")
        log.write("bundle id: \(Bundle.main.bundleIdentifier ?? "nil")")
        log.write("NSHomeDirectory(): \(NSHomeDirectory())")
        log.write("APP_SANDBOX_CONTAINER_ID: \(ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] ?? "nil")")
        log.write("Application Support: \(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.path ?? "nil")")

        if arguments.contains("--keychain-write-file") { writeKeychain(false) }
        if arguments.contains("--keychain-read-file") { readKeychain(false) }
        if arguments.contains("--keychain-delete-file") { deleteKeychain(false) }
        if arguments.contains("--keychain-write-dp") { writeKeychain(true) }
        if arguments.contains("--keychain-read-dp") { readKeychain(true) }
        if arguments.contains("--keychain-delete-dp") { deleteKeychain(true) }

        if arguments.contains("--data-write") { writeData() }
        if arguments.contains("--data-read") { readData() }

        if arguments.contains("--login-status") {
            let status = SMAppService.mainApp.status
            log.write("login item status: \(loginStatusName(status)) raw=\(status.rawValue)")
        }
        if arguments.contains("--login-register") {
            registerLogin()
        }
        if arguments.contains("--login-unregister") {
            unregisterLogin()
        }
        if arguments.contains("--open-login-settings") {
            SMAppService.openSystemSettingsLoginItems()
            log.write("opened System Settings > Login Items")
        }

        if let index = arguments.firstIndex(of: "--set-last-refresh-ago"), arguments.indices.contains(index + 1),
           let seconds = TimeInterval(arguments[index + 1]) {
            let date = Date().addingTimeInterval(-seconds)
            UserDefaults.standard.set(date, forKey: lastRefreshDefaultsKey)
            log.write("set last refresh to \(seconds) s ago (\(date))")
        }
        if arguments.contains("--show-last-refresh") {
            let last = UserDefaults.standard.object(forKey: lastRefreshDefaultsKey) as? Date
            let age = last.map { Date().timeIntervalSince($0) } ?? .infinity
            log.write("last refresh: \(last.map(String.init(describing:)) ?? "nil") age=\(ageDescription(age))")
        }

        log.write("self-test end")
    }

    func writeKeychain(_ dataProtection: Bool) {
        let label = dataProtection ? "data-protection" : "file-based"
        let secret = "spike-test-secret-\(UUID().uuidString)"
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: secret.data(using: .utf8)!
        ]
        if dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
            query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        }
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        log.write("keychain \(label) write: \(secStatusName(status))")
    }

    func readKeychain(_ dataProtection: Bool) {
        let label = dataProtection ? "data-protection" : "file-based"
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        if dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        log.write("keychain \(label) read: requesting item; a Keychain prompt may appear")
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            log.write("keychain \(label) read: ok bytes=\(data.count) sha256=\(fingerprint(data))")
        } else {
            log.write("keychain \(label) read: \(secStatusName(status))")
        }
    }

    func deleteKeychain(_ dataProtection: Bool) {
        let label = dataProtection ? "data-protection" : "file-based"
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        if dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        let status = SecItemDelete(query as CFDictionary)
        log.write("keychain \(label) delete: \(secStatusName(status))")
    }

    func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration("GoScope")
        return try ModelContainer(for: SpikeRecord.self, configurations: configuration)
    }

    func writeData() {
        do {
            let container = try makeContainer()
            let context = ModelContext(container)
            context.insert(SpikeRecord(createdAt: Date()))
            try context.save()
            let count = try context.fetch(FetchDescriptor<SpikeRecord>()).count
            let urls = container.configurations.map(\.url.path).joined(separator: ", ")
            log.write("swiftdata write: ok store=\(urls) rows=\(count)")
        } catch {
            let nsError = error as NSError
            log.write("swiftdata write: error \(nsError.domain) \(nsError.code): \(nsError.localizedDescription)")
        }
    }

    func readData() {
        do {
            let container = try makeContainer()
            let context = ModelContext(container)
            let count = try context.fetch(FetchDescriptor<SpikeRecord>()).count
            let urls = container.configurations.map(\.url.path).joined(separator: ", ")
            log.write("swiftdata read: ok store=\(urls) rows=\(count)")
        } catch {
            let nsError = error as NSError
            log.write("swiftdata read: error \(nsError.domain) \(nsError.code): \(nsError.localizedDescription)")
        }
    }

    func registerLogin() {
        log.write("login item register(): starting; status=\(loginStatusName(SMAppService.mainApp.status))")
        do {
            try SMAppService.mainApp.register()
            log.write("login item register(): returned without error")
        } catch {
            let nsError = error as NSError
            log.write("login item register(): threw \(nsError.domain) code \(nsError.code): \(nsError.localizedDescription)")
        }
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        let status = SMAppService.mainApp.status
        log.write("login item status after register: \(loginStatusName(status)) raw=\(status.rawValue)")
    }

    func unregisterLogin() {
        log.write("login item unregister(): starting; status=\(loginStatusName(SMAppService.mainApp.status))")
        do {
            try SMAppService.mainApp.unregister()
            log.write("login item unregister(): returned without error")
        } catch {
            let nsError = error as NSError
            log.write("login item unregister(): threw \(nsError.domain) code \(nsError.code): \(nsError.localizedDescription)")
        }
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        let status = SMAppService.mainApp.status
        log.write("login item status after unregister: \(loginStatusName(status)) raw=\(status.rawValue)")
    }
}

// MARK: - Entry point

let arguments = CommandLine.arguments
if arguments.contains("--self-test") || arguments.contains("--login-status") || arguments.contains("--login-register")
    || arguments.contains("--login-unregister") || arguments.contains("--keychain-write-file")
    || arguments.contains("--keychain-read-file") || arguments.contains("--keychain-delete-file")
    || arguments.contains("--keychain-write-dp") || arguments.contains("--keychain-read-dp")
    || arguments.contains("--keychain-delete-dp") || arguments.contains("--data-write")
    || arguments.contains("--data-read") {
    SpikeSelfTest().run(arguments)
    exit(EXIT_SUCCESS)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
