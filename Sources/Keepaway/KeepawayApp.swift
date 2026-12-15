import AppKit
import ServiceManagement
import SwiftUI

@main
struct KeepawayApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @AppStorage(SettingsKey.isEnabled) private var isEnabled = true

    var body: some Scene {
        MenuBarExtra("Keepaway", systemImage: isEnabled ? "macwindow.on.rectangle" : "macwindow") {
            AppListView()
                .environment(appDelegate.engine)
        }
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView()
                .environment(appDelegate.engine)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let engine = Engine()

    func applicationDidFinishLaunching(_ notification: Notification) {
        requestAccessibility()
        addLoginItemOnFirstLaunch()
        engine.start()
    }

    /// Adds the login item once. Later launches respect a login item the person turned off since.
    private func addLoginItemOnFirstLaunch() {
        guard !UserDefaults.standard.bool(forKey: SettingsKey.didRegisterLoginItem) else { return }
        do {
            try SMAppService.mainApp.register()
        } catch {
            log.error("could not add the login item: \(error.localizedDescription, privacy: .public)")
        }
        UserDefaults.standard.set(true, forKey: SettingsKey.didRegisterLoginItem)
    }
}
