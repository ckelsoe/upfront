import AppKit
import ServiceManagement
import SwiftUI

@main
struct UpfrontApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @AppStorage(SettingsKey.isEnabled) private var isEnabled = SettingsKey.isEnabledDefault

    var body: some Scene {
        MenuBarExtra {
            AppListView()
                .environment(appDelegate.engine)
                .environment(appDelegate.updates)
        } label: {
            Image(
                nsImage: menuBarIcon(
                    isEnabled ? "macwindow.on.rectangle" : "macwindow", dot: appDelegate.updates.waitingVersion != nil))
        }
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView()
                .environment(appDelegate.engine)
                .environment(appDelegate.updates)
        }
    }
}

/// The menu bar symbol, with a dot at its top right while an update waits (UPDATE-05). A template image, so the menu
/// bar colours it. Nonisolated: AppKit may run the drawing block on any thread.
nonisolated private func menuBarIcon(_ symbol: String, dot: Bool) -> NSImage {
    let config = NSImage.SymbolConfiguration(pointSize: NSFont.systemFontSize, weight: .regular)
    let base = NSImage(systemSymbolName: symbol, accessibilityDescription: "Upfront")!.withSymbolConfiguration(config)!
    guard dot else { return base }
    let image = NSImage(size: base.size, flipped: false) { rect in
        base.draw(in: rect)
        let dot = NSRect(x: rect.maxX - 6, y: rect.maxY - 6, width: 6, height: 6)
        NSGraphicsContext.current?.compositingOperation = .clear  // a gap around the dot keeps it apart from the symbol
        NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        NSBezierPath(ovalIn: dot).fill()
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Upfront, update available"
    return image
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let engine = Engine()
    let updates = Updates()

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
