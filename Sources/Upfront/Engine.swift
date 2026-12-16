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
        Self.importKeepawaySettings(into: defaults)
        rules = activeRules(defaults.dictionary(forKey: SettingsKey.keepOpen) as? KeepOpenRules ?? [:], now: .now)
    }

    func start() {
        importWinDockList()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.appActivated(app) }
        }
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshRunningApps() }
            }
        }
        refreshRunningApps()
        addMouseMonitor()
        // macOS sends no notification when the permission changes, so poll. AXIsProcessTrusted is cheap.
        trustTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkTrust() }
        }
        trustTimer?.tolerance = 0.5
        // The poll can miss a new grant: AXIsProcessTrusted can stay false in a running process until it restarts.
        // macOS posts this undocumented notification when an Accessibility switch changes.
        DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.accessibility.api"), object: nil, queue: .main) { [weak self] _ in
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
        runningApps = NSWorkspace.shared.runningApplications.filter { isUserApp($0) && $0.bundleIdentifier != nil }
    }

    private func checkTrust() {
        let trusted = AXIsProcessTrusted()
        guard trusted != isTrusted else { return }
        isTrusted = trusted
        log.debug("accessibility trusted: \(trusted)")
        // A global mouse monitor added before the permission was given gets no events, so add it again.
        if trusted { addMouseMonitor() }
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
           !isKeptOpen(last.bundleIdentifier, rules: rules, now: .now) {
            hideAfterSwitch(last, newApp: newApp, retry: true)
        }
        lastActiveApp = newApp
    }

    /// Hides the app you switched away from, but only when the new app is on the same display.
    private func hideAfterSwitch(_ last: NSRunningApplication, newApp: NSRunningApplication, retry: Bool) {
        guard isUserApp(last), !last.isHidden else { return }
        let displayCount = NSScreen.screens.count
        let newDisplay = display(of: newApp)
        let lastDisplay = display(of: last)
        if displayCount > 1, newDisplay == nil || lastDisplay == nil, retry {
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
        hideNow(last)
    }

    /// A click on the Dock icon of the front app hides it, as on the Windows taskbar. Keep-open rules do not apply:
    /// the click asks for it.
    private func mouseDown(at point: CGPoint?) {
        guard defaults.bool(forKey: SettingsKey.isEnabled), defaults.bool(forKey: SettingsKey.hideOnReClick),
              let point, let item = dockItem(at: point) else { return }
        // isUserApp, not isHidden: right after a click shows an app, isHidden can still read true.
        guard let front = NSWorkspace.shared.frontmostApplication, isUserApp(front),
              dockItemIsApp(itemURL: item.url, itemTitle: item.title, appURL: front.bundleURL, appName: front.localizedName)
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
            hideNow(front)
        }
    }

    private func hideNow(_ app: NSRunningApplication) {
        let useMinimize = defaults.bool(forKey: SettingsKey.useMinimize)
        let done = useMinimize ? minimize(app) : hide(app)
        log.debug("  \(useMinimize ? "minimize" : "hide") \(app.localizedName ?? "?", privacy: .public): \(done)")
    }

    // MARK: - Imports

    /// Copies the settings of Keepaway, this app's name before version 0.2, once.
    private static func importKeepawaySettings(into defaults: UserDefaults) {
        guard !defaults.bool(forKey: SettingsKey.didImportKeepaway) else { return }
        defaults.set(true, forKey: SettingsKey.didImportKeepaway)
        guard let old = defaults.persistentDomain(forName: "dev.kelsoe.keepaway") else { return }
        let keys = [SettingsKey.isEnabled, SettingsKey.hideOnSwitch, SettingsKey.hideOnReClick, SettingsKey.useMinimize,
                    SettingsKey.keepOpen, SettingsKey.didImportWinDock]
        for key in keys {
            if let value = old[key] { defaults.set(value, forKey: key) }
        }
        log.debug("imported Keepaway settings")
    }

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
