import AppKit
import ApplicationServices
import Core
import Observation
import os

/// Debug messages. To watch them: log stream --level debug --predicate 'subsystem == "dev.kelsoe.upfront"'
let log = Logger(subsystem: "dev.kelsoe.upfront", category: "hide")

/// Watches app switches and Dock clicks, and hides apps.
@Observable
final class Engine {
    /// Apps Upfront may hide that are running now, for the app list.
    private(set) var runningApps: [NSRunningApplication] = []
    /// Upfront has the Accessibility permission.
    private(set) var isTrusted = AXIsProcessTrusted()
    /// Apps that stay open when you switch away from them.
    var rules: KeepOpenRules {
        didSet { UserDefaults.standard.set(activeRules(rules, now: .now), forKey: SettingsKey.keepOpen) }
    }
    /// Apps kept open until they quit. Each also has a Keep Open rule in `rules`, so 0.1.0 data needs no change.
    var untilQuit: Set<String> {
        didSet { UserDefaults.standard.set(untilQuit.sorted(), forKey: SettingsKey.untilQuit) }
    }
    /// Named groups of apps that get a keep-open choice together.
    var sets: [KeepOpenSet] {
        didSet {
            do {
                UserDefaults.standard.set(try JSONEncoder().encode(sets), forKey: SettingsKey.sets)
            } catch {
                log.error("could not save the sets: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
    /// Windows that stay open when the rest of their app minimizes, by process. Kept only while Upfront runs (WINDOW-07).
    private(set) var keptWindows: [pid_t: [AXUIElement]] = [:]

    @ObservationIgnored private var lastActiveApp: NSRunningApplication?
    @ObservationIgnored private var mouseMonitor: Any?
    @ObservationIgnored private var trustTimer: Timer?
    @ObservationIgnored private let defaults = UserDefaults.standard

    /// System apps that are never hidden.
    private let systemBundleIDs: Set<String> = [
        "com.apple.dock", "com.apple.systemuiserver", "com.apple.controlcenter",
        "com.apple.notificationcenterui", "com.apple.WindowManager", "com.apple.loginwindow",
    ]

    init() {
        defaults.register(defaults: SettingsKey.defaults)
        rules = activeRules(defaults.dictionary(forKey: SettingsKey.keepOpen) as? KeepOpenRules ?? [:], now: .now)
        untilQuit = Set(defaults.stringArray(forKey: SettingsKey.untilQuit) ?? [])
        sets = Self.loadSets(from: defaults)
    }

    private static func loadSets(from defaults: UserDefaults) -> [KeepOpenSet] {
        guard let data = defaults.data(forKey: SettingsKey.sets) else { return [] }
        do {
            return try JSONDecoder().decode([KeepOpenSet].self, from: data)
        } catch {
            log.error(
                "could not read the saved sets, so there are none: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }

    func start() {
        importWinDockList()
        // An until-quit app that is not running now quit while Upfront was not running (KEEP-10).
        endUntilQuit(
            of: untilQuit, running: Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)),
            rules: &rules, untilQuit: &untilQuit)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) {
            [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.appActivated(app) }
        }
        center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.refreshRunningApps() }
        }
        center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) {
            [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.appTerminated(app) }
        }
        refreshRunningApps()
        addMouseMonitor()
        pollTrustUntilAllowed()
        // shortcut: polls every 20 s, so with the tolerance a hide can come 30 s late; schedule per end time if that matters.
        // A poll also catches rules that ended while the Mac slept (KEEP-15).
        let ruleTimer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.endRules() }
        }
        ruleTimer.tolerance = 10
        RunLoop.main.add(ruleTimer, forMode: .common)  // .common: it also fires while a menu is open
        // The poll can miss a new grant: AXIsProcessTrusted can stay false in a running process until it restarts.
        // macOS posts this undocumented notification when an Accessibility switch changes.
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.accessibilityChanged() }
        }
    }

    private func accessibilityChanged() {
        log.debug("accessibility settings changed")
        Task {
            try? await Task.sleep(for: .seconds(1))  // the change takes a moment to reach this process
            checkTrust()
            if !isTrusted { relaunch() }
        }
    }

    /// Starts a new copy of Upfront and quits this one, so the new copy reads the permission afresh.
    private func relaunch() {
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments = ["-c", "sleep 0.5; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        do {
            try shell.run()
        } catch {
            log.error("could not relaunch: \(error.localizedDescription, privacy: .public)")
            return
        }
        log.debug("relaunch to read the Accessibility permission")
        NSApp.terminate(nil)
    }

    /// A regular app that Upfront may act on: not Upfront itself and not system UI.
    func isUserApp(_ app: NSRunningApplication) -> Bool {
        app.processIdentifier != ProcessInfo.processInfo.processIdentifier
            && app.activationPolicy == .regular
            && !systemBundleIDs.contains(app.bundleIdentifier ?? "")
    }

    private func refreshRunningApps() {
        let apps = NSWorkspace.shared.runningApplications.filter { isUserApp($0) && $0.bundleIdentifier != nil }
        // This runs on each switch: an unchanged list must not redraw the panel.
        if apps != runningApps { runningApps = apps }
    }

    /// Forgets the app's kept windows (WINDOW-06), and ends its until-quit rule when no other copy runs (KEEP-09).
    private func appTerminated(_ app: NSRunningApplication?) {
        refreshRunningApps()
        guard let app else { return }
        keptWindows[app.processIdentifier] = nil
        guard let id = app.bundleIdentifier, untilQuit.contains(id) else { return }
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.processIdentifier != app.processIdentifier && !$0.isTerminated
        }
        // Only the app that quit: an until-quit app that is not running yet keeps its rule until it runs and quits.
        endUntilQuit(
            of: [id], running: Set(running.compactMap(\.bundleIdentifier)), rules: &rules, untilQuit: &untilQuit)
    }

    // MARK: - Keep-open choices

    /// Gives the apps a keep-open choice. With `keepLonger`, an app keeps a rule that lasts longer (SET-04).
    /// Returns what changed, for a set's note (SET-13).
    @discardableResult
    func apply(_ choice: KeepOpenChoice, to bundleIDs: [String], keepLonger: Bool = false) -> KeepOpenChange {
        choice.apply(to: bundleIDs, rules: &rules, untilQuit: &untilQuit, keepLonger: keepLonger, now: .now)
    }

    func keepsWindow(_ window: AXUIElement, of app: NSRunningApplication) -> Bool {
        keptWindows[app.processIdentifier]?.contains { CFEqual($0, window) } ?? false
    }

    /// Keeps the window open, or not, when the rest of its app minimizes (WINDOW-01).
    func keepWindow(_ window: AXUIElement, of app: NSRunningApplication, _ keep: Bool) {
        var kept = keptWindows[app.processIdentifier, default: []].filter { !CFEqual($0, window) }
        if keep { kept.append(window) }
        keptWindows[app.processIdentifier] = kept.isEmpty ? nil : kept
    }

    /// Removes timed rules that have ended, and hides their apps where a switch away would (KEEP-12 to KEEP-15).
    private func endRules() {
        let ended = endedRules(rules, now: .now)
        guard !ended.isEmpty else { return }
        let front = NSWorkspace.shared.frontmostApplication.flatMap { isUserApp($0) ? $0 : nil } ?? lastActiveApp
        for id in ended {
            let planned = rules[id]?.formatted(.iso8601) ?? "?"
            rules[id] = nil
            // .notice, which macOS keeps: the gap between the planned end and this line shows any App Nap delay.
            log.notice("rule ended for \(id, privacy: .public), planned end \(planned, privacy: .public)")
            // Not running: nothing to hide. Each running copy is decided on its own.
            for app in runningApps where app.bundleIdentifier == id {
                let hides = hidesWhenRuleEnds(
                    isRunning: true, isHidden: app.isHidden, isFront: app.processIdentifier == front?.processIdentifier,
                    onSameDisplay: onSameDisplay(
                        display(of: app), front.flatMap { display(of: $0) },
                        displayCount: NSScreen.screens.count),
                    isEnabled: defaults.bool(forKey: SettingsKey.isEnabled),
                    hidesOnSwitch: defaults.bool(forKey: SettingsKey.hideOnSwitch))
                if hides { hideNow(app, keepingWindows: true) }
            }
        }
    }

    /// Reads the permission. The poll, the Accessibility notification, the panel and Settings call it.
    func checkTrust() {
        let trusted = AXIsProcessTrusted()
        guard trusted != isTrusted else { return }
        isTrusted = trusted
        log.debug("accessibility trusted: \(trusted)")
        // A global mouse monitor added before the permission was given gets no events, so add it again.
        if trusted { addMouseMonitor() }
        pollTrustUntilAllowed()
    }

    /// macOS sends no notification for a grant, so poll each second until Upfront is allowed (PERM-03).
    /// A timer each second all day keeps the Mac from idling. Once Upfront is allowed, the poll stops (PERM-08).
    private func pollTrustUntilAllowed() {
        if isTrusted {
            trustTimer?.invalidate()
            trustTimer = nil
        } else if trustTimer == nil {
            trustTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkTrust() }
            }
            trustTimer?.tolerance = 0.5
        }
    }

    private func addMouseMonitor() {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            // Global display coordinates, top-left origin, as Accessibility uses.
            let point = event.cgEvent?.location
            MainActor.assumeIsolated { self?.mouseDown(at: point) }
        }
    }

    // MARK: - Hiding

    private func appActivated(_ newApp: NSRunningApplication?) {
        refreshRunningApps()
        guard defaults.bool(forKey: SettingsKey.isEnabled) else {
            lastActiveApp = nil  // so turning Upfront on later does not hide a stale app
            return
        }
        guard let newApp else { return }
        // A click on the front app's Dock icon activates it again: mouseDown handles that.
        // Two hides at once make the front app flicker and break each other's checks.
        if lastActiveApp?.processIdentifier == newApp.processIdentifier { return }
        // System UI such as Notification Center is not a switch: keep the last real app.
        guard isUserApp(newApp) else { return }
        log.debug("switch to \(newApp.localizedName ?? "?", privacy: .public)")
        if defaults.bool(forKey: SettingsKey.hideOnSwitch), let last = lastActiveApp,
            !isKeptOpen(last.bundleIdentifier, rules: rules, now: .now)
        {
            hideAfterSwitch(last, newApp: newApp, retry: true)
        }
        lastActiveApp = newApp
    }

    /// Hides the app you switched away from, but only when the new app is on the same display.
    private func hideAfterSwitch(_ last: NSRunningApplication, newApp: NSRunningApplication, retry: Bool) {
        guard isUserApp(last), !last.isHidden else { return }
        let displayCount = NSScreen.screens.count
        // With one display, both apps are on it: skip the two Accessibility lookups (SWITCH-01).
        if displayCount > 1 {
            let newDisplay = display(of: newApp)
            let lastDisplay = display(of: last)
            if newDisplay == nil || lastDisplay == nil, retry {
                // An app that just started may have no window yet: check again once it has one.
                Task {
                    try? await Task.sleep(for: .milliseconds(200))
                    hideAfterSwitch(last, newApp: newApp, retry: false)
                }
                return
            }
            guard onSameDisplay(newDisplay, lastDisplay, displayCount: displayCount) else {
                log.debug("  \(last.localizedName ?? "?", privacy: .public) is on another display: not hidden")
                return
            }
        }
        hideNow(last, keepingWindows: true)
    }

    /// A click on the Dock icon of the front app hides it, as on the Windows taskbar. Keep-open rules do not apply:
    /// the click asks for it.
    private func mouseDown(at point: CGPoint?) {
        guard defaults.bool(forKey: SettingsKey.isEnabled), defaults.bool(forKey: SettingsKey.hideOnReClick),
            let point, let item = dockItem(at: point)
        else { return }
        // isUserApp, not isHidden: right after a click shows an app, isHidden can still read true.
        guard let front = NSWorkspace.shared.frontmostApplication, isUserApp(front),
            dockItemIsApp(
                itemURL: item.url, itemTitle: item.title, appURL: front.bundleURL, appName: front.localizedName)
        else { return }
        // With no window on screen, the click restores a minimized window or opens one: never hide then.
        guard hasWindowOnScreen(front.processIdentifier) else {
            log.debug("Dock click on \(front.localizedName ?? "?", privacy: .public) with no window: macOS restores it")
            return
        }
        let pid = front.processIdentifier
        Task {
            try? await Task.sleep(for: .milliseconds(150))  // let the click reach the app first
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
            hideNow(front, keepingWindows: false)  // a Dock click minimizes kept windows too (WINDOW-05)
        }
    }

    /// Hides or minimizes the app. With `keepingWindows`, minimize leaves its kept windows open (WINDOW-02, WINDOW-08).
    /// Hide mode hides the whole app, so window rules do not apply there (WINDOW-04).
    private func hideNow(_ app: NSRunningApplication, keepingWindows: Bool) {
        let useMinimize = defaults.bool(forKey: SettingsKey.useMinimize)
        let pid = app.processIdentifier
        var kept = keptWindows[pid] ?? []
        let done = useMinimize ? minimize(app, keepingKept: keepingWindows, kept: &kept) : hide(app)
        if kept.count != keptWindows[pid]?.count ?? 0 { keptWindows[pid] = kept.isEmpty ? nil : kept }  // WINDOW-06
        log.debug(
            "  \(useMinimize ? "minimize" : "hide", privacy: .public) \(app.localizedName ?? "?", privacy: .public): \(done)"
        )
    }

    // MARK: - Imports

    /// Copies WinDock's "Never auto-hide" apps once, as apps that are always kept open.
    private func importWinDockList() {
        guard !defaults.bool(forKey: SettingsKey.didImportWinDock) else { return }
        defaults.set(true, forKey: SettingsKey.didImportWinDock)
        let ids = UserDefaults(suiteName: "kr.l2mgroup.WinDock")?.stringArray(forKey: "neverAutoHide") ?? []
        for id in ids where rules[id] == nil {
            rules[id] = .distantFuture
        }
        log.debug("imported \(ids.count) apps from WinDock")
    }
}
