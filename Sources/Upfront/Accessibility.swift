// Accessibility and window server helpers. The Dock click and display logic comes from WinDock (MIT).
import AppKit
import ApplicationServices
import Core

/// Asks macOS to show its Accessibility permission prompt when the app is not yet allowed.
func requestAccessibility() {
    // The value of kAXTrustedCheckOptionPrompt, which the SDK declares as a mutable global that Swift 6 cannot read.
    AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
}

/// Adds Upfront to the Accessibility list, so you only turn on its switch, and opens that list in System Settings.
/// When Upfront is already allowed, macOS shows no prompt and the list opens to manage it.
func openAccessibilitySettings() {
    requestAccessibility()
    NSWorkspace.shared.open(
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
}

/// The Dock icon under a point in global display coordinates (top-left origin), as its app's file URL and title.
func dockItem(at point: CGPoint) -> (url: URL?, title: String?)? {
    var element: AXUIElement?
    guard
        AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &element)
            == .success,
        let element, attribute(element, kAXSubroleAttribute) as? String == "AXApplicationDockItem"
    else { return nil }
    return (attribute(element, kAXURLAttribute) as? URL, attribute(element, kAXTitleAttribute) as? String)
}

/// The display that holds the center of the app's focused, main or first window.
func display(of app: NSRunningApplication) -> CGDirectDisplayID? {
    let appElement = AXUIElementCreateApplication(app.processIdentifier)
    let window =
        axElement(attribute(appElement, kAXFocusedWindowAttribute))
        ?? axElement(attribute(appElement, kAXMainWindowAttribute))
        ?? (attribute(appElement, kAXWindowsAttribute) as? [AXUIElement])?.first
    guard let window,
        let position: CGPoint = axValue(attribute(window, kAXPositionAttribute), .cgPoint, .zero),
        let size: CGSize = axValue(attribute(window, kAXSizeAttribute), .cgSize, .zero)
    else { return nil }
    // Accessibility and CoreGraphics both put the origin at the top left of the main display.
    let center = CGPoint(x: position.x + size.width / 2, y: position.y + size.height / 2)
    var display: CGDirectDisplayID = 0
    var count: UInt32 = 0
    guard CGGetDisplaysWithPoint(center, 1, &display, &count) == .success, count > 0 else { return nil }
    return display
}

/// True when the app has a normal window on screen. Uses the window server, not Accessibility: some apps list
/// hidden helper windows there, which made a click that restores a window look like a click that hides one.
/// Window bounds and owner need no Screen Recording permission.
func hasWindowOnScreen(_ pid: pid_t) -> Bool {
    guard
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]]
    else { return true }  // unknown: hide, as before
    return windows.contains { window in
        window[kCGWindowOwnerPID as String] as? pid_t == pid
            && window[kCGWindowLayer as String] as? Int == 0
            && (window[kCGWindowAlpha as String] as? Double ?? 1) > 0
    }
}

/// Hides the app, as ⌘H does.
func hide(_ app: NSRunningApplication) -> Bool {
    let element = AXUIElementCreateApplication(app.processIdentifier)
    return AXUIElementSetAttributeValue(element, kAXHiddenAttribute as CFString, kCFBooleanTrue) == .success
        || app.hide()
}

/// Minimizes the app's windows into the Dock. With `keepingKept`, the `kept` windows stay open. Removes closed windows
/// from `kept` (WINDOW-06). Hides the app when it has no windows.
func minimize(_ app: NSRunningApplication, keepingKept: Bool, kept: inout [AXUIElement]) -> Bool {
    let element = AXUIElementCreateApplication(app.processIdentifier)
    guard let windows = attribute(element, kAXWindowsAttribute) as? [AXUIElement] else { return hide(app) }
    kept.removeAll { keptWindow in !windows.contains { CFEqual($0, keptWindow) } }
    guard !windows.isEmpty else { return hide(app) }
    let results = windowsToMinimize(windows, keepingKept: keepingKept) { window in kept.contains { CFEqual($0, window) }
    }
    .map { AXUIElementSetAttributeValue($0, kAXMinimizedAttribute as CFString, kCFBooleanTrue) == .success }
    return results.isEmpty || results.contains(true)  // empty: every window is kept (WINDOW-03)
}

/// The app's standard windows with their titles, not its helper windows. A window with no title is "Untitled Window"
/// (WINDOW-01).
func windows(of app: NSRunningApplication) -> [(element: AXUIElement, title: String)] {
    let element = AXUIElementCreateApplication(app.processIdentifier)
    // The panel asks when the app's row redraws, on the main actor: an app that does not answer must not hold it up.
    AXUIElementSetMessagingTimeout(element, 0.25)
    let windows = attribute(element, kAXWindowsAttribute) as? [AXUIElement] ?? []
    return windows.filter { attribute($0, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole }.map { window in
        let title = attribute(window, kAXTitleAttribute) as? String ?? ""
        return (window, title.isEmpty ? "Untitled Window" : title)
    }
}

/// macOS's "Minimize windows into application icon" setting. Without it, minimized windows collect
/// at the right end of the Dock instead of in their app's icon.
var minimizesIntoAppIcon: Bool {
    CFPreferencesAppSynchronize("com.apple.dock" as CFString)
    return CFPreferencesCopyAppValue("minimize-to-application" as CFString, "com.apple.dock" as CFString) as? Bool
        ?? false
}

/// Turns on "Minimize windows into application icon" and restarts the Dock to apply it.
func turnOnMinimizeIntoAppIcon() {
    for (tool, arguments) in [
        ("/usr/bin/defaults", ["write", "com.apple.dock", "minimize-to-application", "-bool", "true"]),
        ("/usr/bin/killall", ["Dock"]),
    ] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        try? process.run()
        process.waitUntilExit()
    }
}

private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

// CF casts with as! are not checked at run time, so these check the type ID first.
private func axElement(_ value: CFTypeRef?) -> AXUIElement? {
    guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
}

private func axValue<T: BitwiseCopyable>(_ value: CFTypeRef?, _ type: AXValueType, _ empty: T) -> T? {
    guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
    var result = empty
    return AXValueGetValue(value as! AXValue, type, &result) ? result : nil
}
