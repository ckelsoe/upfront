import AppKit
import Core
import SwiftUI

/// The panel of the menu bar icon: an on/off switch and every app, each with its keep-open choice.
struct AppListView: View {
    @Environment(Engine.self) private var engine
    @Environment(\.openSettings) private var openSettings
    @AppStorage(SettingsKey.isEnabled) private var isEnabled = true
    @AppStorage(SettingsKey.hideOnSwitch) private var hideOnSwitch = true
    @State private var listHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: $isEnabled) {
                Text("Keepaway").font(.headline)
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
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                // A scroll view has no height of its own, and this window takes the height of its content.
                .frame(height: min(listHeight, 440))
            }
            .disabled(!isEnabled)

            Divider()
            HStack {
                Button("Settings…") {
                    NSApp.activate()  // the app has no Dock icon, so Settings would open behind other windows
                    openSettings()
                }
                .keyboardShortcut(",")
                Spacer()
                Button("Quit Keepaway") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .padding(12)
        }
        .frame(width: 340)
    }

    /// Running apps, plus apps with a keep-open rule that are not running, by name.
    private var rows: [AppRowData] {
        var rows = engine.runningApps.map {
            AppRowData(id: $0.bundleIdentifier ?? "", name: $0.localizedName ?? $0.bundleIdentifier ?? "?", icon: $0.icon, isRunning: true)
        }
        let running = Set(rows.map(\.id))
        for id in engine.rules.keys where !running.contains(id) {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            rows.append(AppRowData(id: id, name: url.map(appName) ?? id,
                                   icon: url.map { NSWorkspace.shared.icon(forFile: $0.path) }, isRunning: false))
        }
        return rows.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func appName(_ url: URL) -> String {
        FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    private func openAccessibilitySettings() {
        requestAccessibility()  // adds Keepaway to the list, so you only turn on its switch
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

struct AppRowData: Identifiable {
    let id: String  // bundle ID
    let name: String
    let icon: NSImage?
    let isRunning: Bool
}

private struct AppRow: View {
    @Environment(Engine.self) private var engine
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
                Button("Auto-Hide") { engine.rules[row.id] = nil }
                Button("Keep Open") { engine.rules[row.id] = .distantFuture }
                Divider()
                ForEach(KeepOpenTime.allCases, id: \.self) { time in
                    Button(time.title) { engine.rules[row.id] = time.end(from: .now) }
                }
            } label: {
                Text(statusText(end: end, now: now))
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
}
