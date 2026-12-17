import AppKit
import Core
import SwiftUI

/// The panel of the menu bar icon: an on/off switch, every app with its keep-open choice, and sets of apps.
struct AppListView: View {
    @Environment(Engine.self) private var engine
    @Environment(Updates.self) private var updates
    @Environment(\.openSettings) private var openSettings
    @AppStorage(SettingsKey.isEnabled) private var isEnabled = true
    @AppStorage(SettingsKey.hideOnSwitch) private var hideOnSwitch = true
    @State private var listHeight: CGFloat = 0
    @State private var isNamingSet = false
    @State private var setName = ""
    @FocusState private var isSetNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A scheduled check found an update; its window waits behind other windows (UPDATE-05, UPDATE-08).
            if let version = updates.waitingVersion {
                HStack {
                    Label("Upfront \(version) is available", systemImage: "arrow.down.circle")
                    Spacer()
                    Button("Show") {
                        NSApp.activate()  // as for Settings…: Sparkle's own activation can leave its window behind
                        updates.checkForUpdates()
                    }
                }
                .padding(12)
                Divider()
            }
            Toggle(isOn: $isEnabled) {
                Text("Upfront").font(.headline)
                Text("Hides the app you switch away from.")
            }
            .toggleStyle(.switch)
            .padding(12)

            if !engine.isTrusted {
                HStack {
                    Label("Accessibility permission needed", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Allow…", action: openAccessibilitySettings)
                }
                .padding([.horizontal, .bottom], 12)
            }

            Divider()
            if !hideOnSwitch {
                Text("Hiding on switch is off in Settings, so these choices have no effect.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding([.horizontal, .top], 12)
            }
            // Redraws each minute, so the time left counts down and ended rules show Auto-hide.
            // Uses .now, not the context's date: that is the start of the minute, which adds a minute.
            TimelineView(.everyMinute) { _ in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(rows) { row in
                            AppRow(row: row, now: .now)
                        }
                    }
                    .padding(.vertical, 6)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.height
                    } action: {
                        listHeight = $0
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                // A scroll view has no height of its own, and this window takes the height of its content.
                .frame(height: min(listHeight, 440))
            }
            .disabled(!isEnabled)

            if isNamingSet {
                Divider()
                HStack {
                    TextField("Set name", text: $setName)
                        .textFieldStyle(.roundedBorder)
                        .focused($isSetNameFocused)
                        .onAppear { isSetNameFocused = true }
                        .onSubmit(saveSet)
                    Button("Cancel") { isNamingSet = false }
                    Button("Save", action: saveSet)
                        .disabled(newSet == nil)
                }
                .padding(12)
            }

            Divider()
            HStack {
                Button("Settings…") {
                    NSApp.activate()  // the app has no Dock icon, so Settings would open behind other windows
                    openSettings()
                }
                .keyboardShortcut(",")
                Spacer()
                setsMenu
                    .disabled(!isEnabled)
                Spacer()
                Button("Quit Upfront") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .padding(12)
        }
        .frame(width: 340)
    }

    /// Each set with the row choices and Delete Set, and a choice to save the kept-open apps as a set.
    private var setsMenu: some View {
        Menu("Sets") {
            ForEach(engine.sets, id: \.name) { set in
                Menu(set.name) {
                    choiceButtons { engine.apply($0, to: set.bundleIDs, keepLonger: true) }
                    Divider()
                    Button("Delete Set") { engine.sets.delete(set) }
                }
            }
            if !engine.sets.isEmpty { Divider() }
            Button("Save Kept-Open Apps as Set…") {
                setName = ""
                isNamingSet = true
            }
            .disabled(activeRules(engine.rules, now: .now).isEmpty)
        }
        .menuStyle(.button)
        .fixedSize()
    }

    /// The set the name field would save, or nil when Save is disabled (SET-01).
    private var newSet: KeepOpenSet? { KeepOpenSet(name: setName, rules: engine.rules, now: .now) }

    private func saveSet() {
        guard let newSet else { return }
        engine.sets.save(newSet)
        isNamingSet = false
    }

    /// Running apps, plus apps with a keep-open rule that are not running, by name.
    private var rows: [AppRowData] {
        var rows = engine.runningApps.map {
            AppRowData(
                id: $0.bundleIdentifier ?? "", name: $0.localizedName ?? $0.bundleIdentifier ?? "?", icon: $0.icon,
                app: $0)
        }
        let running = Set(rows.map(\.id))
        for id in engine.rules.keys where !running.contains(id) {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            rows.append(
                AppRowData(
                    id: id, name: url.map(appName) ?? id,
                    icon: url.map { NSWorkspace.shared.icon(forFile: $0.path) }, app: nil))
        }
        return rows.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func appName(_ url: URL) -> String {
        FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    private func openAccessibilitySettings() {
        requestAccessibility()  // adds Upfront to the list, so you only turn on its switch
        NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

struct AppRowData: Identifiable {
    let id: String  // bundle ID
    let name: String
    let icon: NSImage?
    let app: NSRunningApplication?  // nil when not running
    var isRunning: Bool { app != nil }
}

/// The keep-open choices of an app's or a set's menu.
@ViewBuilder
private func choiceButtons(_ choose: @escaping (KeepOpenChoice) -> Void) -> some View {
    ForEach([KeepOpenChoice.autoHide, .keepOpen, .untilQuit], id: \.self) { choice in
        Button(choice.title) { choose(choice) }
    }
    Divider()
    ForEach(KeepOpenTime.allCases, id: \.self) { time in
        Button(KeepOpenChoice.timed(time).title) { choose(.timed(time)) }
    }
}

private struct AppRow: View {
    @Environment(Engine.self) private var engine
    @AppStorage(SettingsKey.useMinimize) private var useMinimize = false
    let row: AppRowData
    let now: Date

    var body: some View {
        let end = engine.rules[row.id]
        let keptOpen = isKeptOpen(row.id, rules: engine.rules, now: now)
        HStack(spacing: 8) {
            Group {
                if let icon = row.icon {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: "app")
                }
            }
            .frame(width: 20, height: 20)
            Text(row.name)
                .lineLimit(1)
                .foregroundStyle(row.isRunning ? .primary : .secondary)
            Spacer(minLength: 8)
            Menu {
                choiceButtons { engine.apply($0, to: [row.id]) }
                // Hide mode hides whole apps, so it has no window choices (WINDOW-04).
                if useMinimize, let app = row.app {
                    windowChoices(app)
                }
            } label: {
                Text(statusText(end: end, untilQuit: engine.untilQuit.contains(row.id), now: now))
                    .foregroundStyle(keptOpen ? Color.accentColor : .secondary)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .help(row.isRunning ? row.id : "\(row.id) (not running)")
    }

    /// Each window of the app by title, with Keep This Window Open (WINDOW-01). Read when the menu builds, so a title
    /// can be up to a minute old; the window itself, not its title, is what is kept.
    @ViewBuilder
    private func windowChoices(_ app: NSRunningApplication) -> some View {
        let appWindows = windows(of: app)
        if !appWindows.isEmpty {
            Section("Windows") {
                ForEach(appWindows.indices, id: \.self) { index in
                    let window = appWindows[index].element
                    Menu(appWindows[index].title) {
                        Toggle(
                            "Keep This Window Open",
                            isOn: Binding(
                                get: { engine.keepsWindow(window, of: app) },
                                set: { engine.keepWindow(window, of: app, $0) }))
                    }
                }
            }
        }
    }
}
