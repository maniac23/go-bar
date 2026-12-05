import SwiftUI
import AppKit

// Throwaway native validation harness for issue #15.
// It intentionally uses in-memory state and system colours: the question is
// whether the Settings scene, SecureField, alert, toolbar tabs, and appearance
// picker behave natively, not whether they match the HTML pixel for pixel.

enum ConnectionState: String, CaseIterable, Identifiable {
    case connected = "Connected"
    case rejected = "Key rejected (401)"
    case forbidden = "Can’t read usage (403)"
    case offline = "Offline"
    case notConnected = "Not connected"

    var id: String { rawValue }

    var dotColor: Color? {
        switch self {
        case .connected: return .green
        case .rejected: return .red
        case .forbidden: return .orange
        case .offline: return .gray
        case .notConnected: return nil
        }
    }

    var title: String {
        switch self {
        case .connected: return "Connected"
        case .rejected: return "Key rejected"
        case .forbidden: return "Can’t read Go usage"
        case .offline: return "Offline"
        case .notConnected: return "Not connected"
        }
    }

    var detail: String {
        switch self {
        case .connected: return "Last checked 2:14 PM"
        case .rejected: return "OpenCode Go didn’t accept it"
        case .forbidden: return "Valid, but no usage access"
        case .offline: return "Last checked 2:14 PM · Showing the last reading"
        case .notConnected: return "Add a read-only key to see your allowance."
        }
    }

    var primaryAction: String {
        switch self {
        case .notConnected: return "Add Key"
        case .offline: return "Try Again"
        default: return "Replace Key…"
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"
    var id: String { rawValue }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case connection = "Connection"
    case general = "General"
    case data = "Data"
    case about = "About"
    var id: String { rawValue }
}

@MainActor
final class PrototypeModel: ObservableObject {
    @Published var connection: ConnectionState = .connected
    @Published var last4: String = "a91f"
    @Published var appearance: Appearance = .system
    @Published var historyPaused: Bool = false

    var hasKey: Bool { connection != .notConnected }

    func deleteLocalData() {
        connection = .notConnected
        last4 = ""
        historyPaused = false
    }
}

@main
struct GoBarSettingsNativeApp: App {
    @StateObject private var model = PrototypeModel()

    var body: some Scene {
        WindowGroup("GoBar Settings — Native Validation") {
            LauncherView(model: model)
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView(model: model)
        }
    }
}

struct LauncherView: View {
    @ObservedObject var model: PrototypeModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("GoBar Settings")
                .font(.title2.weight(.semibold))
            Text("Native validation harness for issue #15. System controls, in-memory state, no networking or Keychain.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Picker("Connection state", selection: $model.connection) {
                ForEach(ConnectionState.allCases) { state in
                    Text(state.rawValue).tag(state)
                }
            }
            .pickerStyle(.menu)

            Toggle("History export paused (429)", isOn: $model.historyPaused)

            HStack(spacing: 10) {
                Button("Open Settings") { openSettings() }
                    .keyboardShortcut(",", modifiers: .command)
                Text("or press ⌘,")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Try: Replace Key… then Return, Escape, a key containing “bad” or “forbidden”, the delete alert, and System / Light / Dark.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(width: 500, alignment: .leading)
    }
}

struct SettingsView: View {
    @ObservedObject var model: PrototypeModel

    @State private var tab: SettingsTab = .connection
    @State private var keyFieldVisible = false
    @State private var keyDraft = ""
    @State private var keyError: String?
    @State private var checkingKey = false
    @State private var refreshing = false
    @State private var showDelete = false
    @State private var confirmation: String?

    private let consoleURL = URL(string: "https://opencode.ai/console")!
    private let docsURL = URL(string: "https://github.com/maniac23/go-bar")!

    private var alertTitle: String {
        model.hasKey ? "Sign out and delete local data?" : "Delete all local data?"
    }

    private var alertMessage: String {
        model.hasKey
            ? "This removes your API key and all usage history from this Mac. Your OpenCode Go account and preferences aren’t changed. This can’t be undone."
            : "This removes all usage history from this Mac. No API key is stored. This can’t be undone."
    }

    private var deleteLabel: String {
        model.hasKey ? "Sign Out and Delete" : "Delete All Local Data"
    }

    var body: some View {
        TabView(selection: $tab) {
            ConnectionPane(
                model: model,
                keyFieldVisible: $keyFieldVisible,
                keyDraft: $keyDraft,
                keyError: $keyError,
                checkingKey: checkingKey,
                refreshing: refreshing,
                consoleURL: consoleURL,
                primaryAction: primaryAction,
                submit: submitKey,
                cancel: cancelKey,
                retry: retryConnection,
                showDelete: $showDelete
            )
            .tabItem { Text("Connection") }
            .tag(SettingsTab.connection)

            GeneralPane(
                model: model,
                refreshing: refreshing,
                refresh: refreshNow
            )
            .tabItem { Text("General") }
            .tag(SettingsTab.general)

            DataPane(
                model: model,
                retryHistory: retryHistory
            )
            .tabItem { Text("Data") }
            .tag(SettingsTab.data)

            AboutPane(docsURL: docsURL)
                .tabItem { Text("About") }
                .tag(SettingsTab.about)
        }
        .frame(width: 560, height: 500)
        .onAppear { applyAppearance(model.appearance) }
        .onChange(of: model.appearance) { _, newValue in
            applyAppearance(newValue)
        }
        .alert(alertTitle, isPresented: $showDelete) {
            Button("Cancel", role: .cancel) {}
            Button(deleteLabel, role: .destructive) {
                let hadKey = model.hasKey
                model.deleteLocalData()
                keyFieldVisible = false
                keyDraft = ""
                keyError = nil
                flash(hadKey ? "Signed out. Local data deleted." : "Local data deleted.")
            }
        } message: {
            Text(alertMessage)
        }
        .overlay(alignment: .bottom) {
            if let confirmation {
                Text(confirmation)
                    .font(.caption)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.16), value: confirmation)
    }

    private func applyAppearance(_ appearance: Appearance) {
        switch appearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func primaryAction() {
        if model.connection == .offline {
            retryConnection()
        } else {
            keyFieldVisible = true
            keyError = nil
        }
    }

    private func submitKey() {
        let value = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            keyError = "Enter a key first."
            return
        }
        checkingKey = true
        keyError = nil

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            checkingKey = false
            model.last4 = String(value.suffix(4))

            if value.localizedCaseInsensitiveContains("bad") {
                model.connection = .rejected
                keyError = "That key was rejected. Check that it’s a Read only key, then try again."
            } else if value.localizedCaseInsensitiveContains("forbidden") {
                model.connection = .forbidden
                keyError = "This key can’t read Go usage. Add usage access in the OpenCode Console, or use a different key."
            } else {
                model.connection = .connected
                keyDraft = ""
                keyFieldVisible = false
                flash("Key saved. GoBar is checking your allowance.")
            }
        }
    }

    private func cancelKey() {
        keyFieldVisible = false
        keyDraft = ""
        keyError = nil
        checkingKey = false
    }

    private func retryConnection() {
        guard model.connection == .offline else {
            primaryAction()
            return
        }
        refreshing = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            refreshing = false
            model.connection = .connected
            flash("Connected.")
        }
    }

    private func refreshNow() {
        if model.connection == .offline {
            retryConnection()
            return
        }
        flash("Refresh requested.")
    }

    private func retryHistory() {
        model.historyPaused = false
        flash("History updated.")
    }

    private func flash(_ text: String) {
        confirmation = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if confirmation == text {
                confirmation = nil
            }
        }
    }
}

struct ConnectionPane: View {
    @ObservedObject var model: PrototypeModel
    @Binding var keyFieldVisible: Bool
    @Binding var keyDraft: String
    @Binding var keyError: String?
    var checkingKey: Bool
    var refreshing: Bool
    var consoleURL: URL
    var primaryAction: () -> Void
    var submit: () -> Void
    var cancel: () -> Void
    var retry: () -> Void
    @Binding var showDelete: Bool

    private var busy: Bool { checkingKey || refreshing }

    private var statusTitle: String {
        if busy { return "Checking…" }
        return model.connection.title
    }

    private var statusDetail: String {
        if busy { return "Trying OpenCode Go" }
        if model.hasKey && !model.last4.isEmpty {
            return "Key ending \(model.last4) · \(model.connection.detail)"
        }
        return model.connection.detail
    }

    private var primaryLabel: String {
        if model.connection == .offline { return "Try Again" }
        if !model.hasKey { return "Add Key" }
        return "Replace Key…"
    }

    var body: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 8) {
                    if busy {
                        ProgressView()
                            .controlSize(.small)
                            .padding(.top, 2)
                    } else if let color = model.connection.dotColor {
                        Circle()
                            .fill(color)
                            .frame(width: 8, height: 8)
                            .padding(.top, 4)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusTitle)
                            .font(.headline)
                        Text(statusDetail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 12)

                    if !keyFieldVisible && !busy {
                        VStack(alignment: .trailing, spacing: 4) {
                            Button(primaryLabel) {
                                if model.connection == .offline {
                                    retry()
                                } else {
                                    primaryAction()
                                }
                            }
                            if model.connection == .forbidden {
                                Link("Open Console", destination: consoleURL)
                                    .font(.caption)
                            }
                        }
                    }
                }

                if let keyError, !keyFieldVisible {
                    Text(keyError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            if keyFieldVisible {
                Section {
                    SecureField("Paste your read-only key", text: $keyDraft)
                        .textContentType(.password)
                        .onSubmit(submit)
                        .onExitCommand { cancel() }
                        .disabled(busy)

                    HStack {
                        Button {
                            submit()
                        } label: {
                            if busy {
                                HStack(spacing: 6) {
                                    ProgressView().controlSize(.small)
                                    Text("Checking…")
                                }
                            } else {
                                Text("Add")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(busy || keyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        Button("Cancel") { cancel() }
                            .keyboardShortcut(.cancelAction)
                            .disabled(busy)
                    }

                    if let keyError {
                        Text(keyError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text(model.hasKey ? "New read-only key" : "Read-only key")
                } footer: {
                    Text("Use a Read only key from the OpenCode Console. GoBar never shows it again.")
                }
            }

            Section {
                Link("Create a Read only key in the OpenCode Console.", destination: consoleURL)
                Text("GoBar uses the key only to read your allowance. It never changes your plan, sends requests, or sees your prompts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button(model.hasKey ? "Sign out and delete local data…" : "Delete All Local Data…", role: .destructive) {
                    showDelete = true
                }
                Text(model.hasKey
                     ? "Removes the key and all history from this Mac."
                     : "Removes all history from this Mac. No key is stored.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct GeneralPane: View {
    @ObservedObject var model: PrototypeModel
    var refreshing: Bool
    var refresh: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent("Allowance", value: "about every 5 minutes")
                LabeledContent("Usage history", value: "about every 30 minutes")
                LabeledContent("Models", value: "about once a day")

                Button {
                    refresh()
                } label: {
                    if refreshing {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("Checking…")
                        }
                    } else {
                        Text("Refresh Now")
                    }
                }
                .disabled(refreshing)
            } header: {
                Text("Refresh")
            } footer: {
                Text("Targets, not guarantees. GoBar catches up when your Mac wakes.")
            }

            Section {
                Picker("Appearance", selection: $model.appearance) {
                    ForEach(Appearance.allCases) { appearance in
                        Text(appearance.rawValue).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)

                Text("The status item always follows the system.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Appearance")
            }
        }
        .formStyle(.grouped)
    }
}

struct DataPane: View {
    @ObservedObject var model: PrototypeModel
    var retryHistory: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent("Usage history", value: "Keep 30 days")
                LabeledContent("Storage", value: "On this Mac only")

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("History export")
                        Text(model.historyPaused ? "Paused · retry 40 s" : "Last updated 2:14 PM")
                            .font(.caption)
                            .foregroundStyle(model.historyPaused ? .orange : .secondary)
                    }
                    Spacer()
                    if model.historyPaused {
                        Button("Retry") { retryHistory() }
                    }
                }
            } footer: {
                Text("Readings live in a local SwiftData store. The key lives in the macOS Keychain. Nothing is synced or uploaded.")
            }
        }
        .formStyle(.grouped)
    }
}

struct AboutPane: View {
    var docsURL: URL

    var body: some View {
        Form {
            Section {
                Text("GoBar shows your OpenCode Go allowance at a glance, without changing anything.")
            }

            Section {
                LabeledContent("Version", value: "0.1.0 (1)")
                LabeledContent("Privacy", value: "On this Mac only")
            }

            Section {
                Text("Your key stays on this Mac. Nothing is sent anywhere except OpenCode Go.")
                Text("GoBar is read-only. It never changes your plan, sends requests, or sees your prompts.")
            }

            Section {
                Link("Read the GoBar docs", destination: docsURL)
            }
        }
        .formStyle(.grouped)
    }
}
