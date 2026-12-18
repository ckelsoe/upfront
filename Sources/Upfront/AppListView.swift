import AppKit
import Core
import SwiftUI

/// The panel of the menu bar icon: an on/off switch, a filter, the sets, and every app with its keep-open choice.
struct AppListView: View {
    @Environment(Engine.self) private var engine
    @Environment(Updates.self) private var updates
    @Environment(\.openSettings) private var openSettings
    @AppStorage(SettingsKey.isEnabled) private var isEnabled = SettingsKey.isEnabledDefault
    @AppStorage(SettingsKey.hideOnSwitch) private var hideOnSwitch = SettingsKey.hideOnSwitchDefault
    @State private var listHeight: CGFloat = 0
    @State private var filter = ""
    @State private var isNamingSet = false
    @State private var setName = ""
    @State private var setToDelete: KeepOpenSet?
    /// The time the rows show. It changes on open, on each minute and when the rules change.
    /// A keystroke in the filter leaves it as it is, so unchanged rows skip their redraw.
    @State private var now = Date.now
    @State private var appInfo = AppInfoCache()
    @FocusState private var isSetNameFocused: Bool
    @FocusState private var isFilterFocused: Bool

    var body: some View {
        panel(now: now)
            .frame(width: 340)
            // Before the first frame: the panel keeps its state while closed, so `now` is from the last opening.
            .onAppear {
                now = .now
                engine.checkTrust()  // Upfront polls the permission only until it is allowed (PERM-08)
            }
            // While the panel is open, the time left counts down and an app whose rule ended leaves "Kept open".
            .task {
                while (try? await Task.sleep(
                    for: .seconds(60 - Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)))) != nil
                {
                    now = .now
                }
            }
            .onChange(of: engine.rules) { now = .now }  // a new rule's time left starts from the time of the choice
            // A filter left from the last opening would make apps look gone; the filter never has focus on open.
            .onDisappear {
                filter = ""
                isFilterFocused = false
                appInfo.removeAll()  // an app installed or removed since then shows as it is now
            }
            .alert(
                "Delete the set “\(setToDelete?.name ?? "")”?",
                isPresented: Binding(get: { setToDelete != nil }, set: { if !$0 { setToDelete = nil } }),
                presenting: setToDelete
            ) { set in
                Button("Delete", role: .destructive) { engine.sets.delete(set) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Its apps keep their current choices.")
            }
    }

    private func panel(now: Date) -> some View {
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
                Text(keptOpenSummary(count: activeRules(engine.rules, now: now).count))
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
            FilterField(text: $filter, isFocused: $isFilterFocused)
                .disabled(isNamingSet)  // Save stores every kept-open app, so they all stay in view
                .padding([.horizontal, .top], 12)
            ScrollView {
                list(now: now)
                    .padding(.bottom, 6)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.height
                    } action: {
                        listHeight = $0
                    }
            }
            .scrollBounceBehavior(.basedOnSize)
            // A scroll view has no height of its own, and this window takes the height of its content.
            .frame(height: min(listHeight, 440))
            .disabled(!isEnabled)

            Divider()
            HStack {
                Button("Settings…") {
                    NSApp.activate()  // the app has no Dock icon, so Settings would open behind other windows
                    openSettings()
                }
                .keyboardShortcut(",")
                Spacer()
                Button("Quit Upfront") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .padding(12)
        }
    }

    /// Sets, then apps kept open, then the other running apps, each by name and cut down by the filter (PANEL-01 to 03).
    @ViewBuilder
    private func list(now: Date) -> some View {
        let sets = engine.sets.filter { nameMatches($0.name, filter: filter) }
        let running = Dictionary(
            engine.runningApps.compactMap { app in app.bundleIdentifier.map { ($0, app) } },
            uniquingKeysWith: { a, _ in a })
        // Running apps, plus apps with a keep-open rule that are not running, by name.
        let allRows = Set(running.keys).union(engine.rules.keys).map { row(for: $0, running[$0]) }.sorted(by: byName)
        let apps = allRows.filter { nameMatches($0.name, filter: filter) }
        let (kept, others) = appSections(apps, id: \.id, isRunning: \.isRunning, rules: engine.rules, now: now)
        VStack(alignment: .leading, spacing: 0) {
            if !sets.isEmpty {
                sectionHeader("Sets")
                ForEach(sets, id: \.name) { set in
                    SetRow(set: set, apps: set.bundleIDs.map { row(for: $0, running[$0]) }.sorted(by: byName), now: now)
                    {
                        setToDelete = set
                    }
                }
            }
            if !kept.isEmpty {
                HStack {
                    sectionHeader("Kept open")
                    Spacer()
                    Button("Save as Set…") {
                        filter = ""
                        setName = ""
                        isNamingSet = true
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                }
                if isNamingSet { setNameField(now: now) }
                ForEach(kept) { AppRow(row: $0, now: now) }
            }
            if !others.isEmpty {
                sectionHeader("Hides when you leave")
                ForEach(others) { AppRow(row: $0, now: now) }
            }
            let text = filter.trimmingCharacters(in: .whitespaces)
            if sets.isEmpty, kept.isEmpty, others.isEmpty, !text.isEmpty {
                Text("No apps match “\(text)”.")
                    .foregroundStyle(.secondary)
                    .padding(12)
            }
        }
    }

    /// A section title, as in a macOS sidebar.
    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 12)
            .padding(.top, 8)
    }

    /// The name field of Save as Set… Save stores the kept-open apps; a set with that name is replaced (SET-01, SET-02).
    private func setNameField(now: Date) -> some View {
        let replaced = engine.sets.named(setName)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                TextField("Set name", text: $setName)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Set name")
                    .focused($isSetNameFocused)
                    .onAppear { isSetNameFocused = true }
                    .onSubmit(saveSet)
                Button("Cancel") { isNamingSet = false }
                Button(replaced == nil ? "Save" : "Replace", action: saveSet)
                    .disabled(KeepOpenSet(name: setName, rules: engine.rules, now: now) == nil)
            }
            if let replaced {
                Text("Replaces the set “\(replaced.name)”.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    /// Reads the name when called, not from the last redraw: Return can come before the redraw of the last key.
    private func saveSet() {
        guard let set = KeepOpenSet(name: setName, rules: engine.rules, now: .now) else { return }
        engine.sets.save(set)
        isNamingSet = false
    }

    /// The row of an app: running, installed but not running, or not installed (its bundle ID in grey, SET-10).
    private func row(for id: String, _ app: NSRunningApplication?) -> AppRowData {
        let info = appInfo.info(for: id, app: app)
        return AppRowData(id: id, name: info.name, icon: info.icon, app: app)
    }

    private func byName(_ a: AppRowData, _ b: AppRowData) -> Bool {
        a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
    }
}

/// App names and icons, looked up once while the panel is open. LaunchServices and icon loads are too slow for each
/// keystroke. Also, an icon that stays the same object lets an unchanged row skip its redraw.
final class AppInfoCache {
    private var items: [String: (name: String, icon: NSImage?)] = [:]

    func info(for id: String, app: NSRunningApplication?) -> (name: String, icon: NSImage?) {
        // A running app's name can differ from its file name, so the two are kept apart. Bundle IDs have no spaces.
        let key = app == nil ? "installed " + id : id
        if let item = items[key] { return item }
        let item: (name: String, icon: NSImage?)
        if let app {
            item = (app.localizedName ?? id, app.icon)
        } else {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            item = (
                url.map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") }
                    ?? id,
                url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            )
        }
        items[key] = item
        return item
    }

    func removeAll() { items.removeAll() }
}

/// The filter field: a magnifying glass, a solid background and an edge you can see, so it stands out on the glass
/// panel, where the rounded-border style almost vanishes (PANEL-07).
private struct FilterField: View {
    @Environment(\.isEnabled) private var isEnabled
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        let focused = isFocused.wrappedValue
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .focused(isFocused)
                .accessibilityLabel("Filter apps and sets")
                // Drawn by hand: the system placeholder is too faint to read (about 2:1).
                .overlay(alignment: .leading) {
                    if text.isEmpty {
                        Text("Filter apps and sets")
                            .foregroundStyle(.primary.opacity(0.65))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Clear filter")
                .help("Clear filter")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 7))
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(
                    focused ? Color.accentColor : Color(nsColor: .secondaryLabelColor), lineWidth: focused ? 2 : 1)
        }
        // A click anywhere in the box, the magnifying glass included, starts typing, as in a native search field.
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
        .opacity(isEnabled ? 1 : 0.5)  // the colours are fixed, so dim the field by hand while it is disabled
    }
}

nonisolated struct AppRowData: Identifiable, Equatable {  // nonisolated: AppRow compares it in its ==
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

/// A set: name, app count and status, one choice menu for all its apps, and a disclosure with its apps
/// (SET-09, SET-10).
private struct SetRow: View {
    @Environment(Engine.self) private var engine
    let set: KeepOpenSet
    let apps: [AppRowData]
    let now: Date
    let delete: () -> Void
    @State private var isExpanded = false
    /// What the last choice for this set did; the next choice replaces it (SET-13).
    @State private var note: String?

    var body: some View {
        let status = set.status(rules: engine.rules, now: now)
        let anyKept = set.bundleIDs.contains { isKeptOpen($0, rules: engine.rules, now: now) }
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(spacing: 0) {
                ForEach(apps) { AppRow(row: $0, now: now) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(set.name).lineLimit(1)
                    if !set.bundleIDs.isEmpty {
                        Text(appCount(set.bundleIDs.count)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Menu {
                        // A set with no apps has nothing to choose for, but it can still be deleted (SET-12).
                        Group {
                            choiceButtons { note = engine.apply($0, to: set.bundleIDs, keepLonger: true).setNote }
                        }
                        .disabled(set.bundleIDs.isEmpty)
                        Divider()
                        Button("Delete Set…", action: delete)
                    } label: {
                        Text(status).foregroundStyle(anyKept ? Color.accentColor : .secondary)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.borderless)
                    .fixedSize()
                    .accessibilityLabel("\(set.name), \(status)")
                }
                if let note {
                    Text(note).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.trailing, 12)  // the app rows below bring their own
        }
        .padding(.leading, 12)
        .padding(.vertical, 4)
    }
}

/// Equatable, so a row whose app and time did not change skips its redraw when the panel redraws. Changes to the
/// engine's rules, sets or windows still redraw it.
private struct AppRow: View, Equatable {
    @Environment(Engine.self) private var engine
    @AppStorage(SettingsKey.useMinimize) private var useMinimize = SettingsKey.useMinimizeDefault
    let row: AppRowData
    let now: Date

    nonisolated static func == (a: AppRow, b: AppRow) -> Bool { a.row == b.row && a.now == b.now }

    var body: some View {
        let status = statusText(end: engine.rules[row.id], untilQuit: engine.untilQuit.contains(row.id), now: now)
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
                setChoices
                // Hide mode hides whole apps, so it has no window choices (WINDOW-04).
                if useMinimize, let app = row.app {
                    windowChoices(app)
                }
            } label: {
                // An app that hides shows only the menu's chevron, so the kept-open apps stand out (PANEL-02).
                if keptOpen { Text(status).foregroundStyle(Color.accentColor) }
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .fixedSize()
            .accessibilityLabel("\(row.name), \(status)")  // PANEL-05
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .help(row.isRunning ? "" : "Not running")
    }

    /// Each set, with a check mark when it holds the app; a choice adds or removes the app (SET-11).
    @ViewBuilder
    private var setChoices: some View {
        if !engine.sets.isEmpty {
            Divider()
            Menu("Sets") {
                ForEach(engine.sets, id: \.name) { set in
                    Toggle(
                        set.name,
                        isOn: Binding(
                            get: { set.bundleIDs.contains(row.id) },
                            set: { engine.sets.save(set.including(row.id, $0)) }))
                }
            }
        }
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
