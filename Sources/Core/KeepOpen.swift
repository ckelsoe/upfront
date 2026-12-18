import CoreGraphics
import Foundation

/// Apps that stay open when you switch away from them: bundle ID to the time the rule ends.
/// `Date.distantFuture` keeps the app open until you change it.
public typealias KeepOpenRules = [String: Date]

/// True for a rule with no end time: Keep Open, or until quit (KEEP-01, KEEP-08).
public func isIndefinite(_ end: Date) -> Bool { end == .distantFuture }

/// True while the app has a keep-open rule that has not ended.
public func isKeptOpen(_ bundleID: String?, rules: KeepOpenRules, now: Date) -> Bool {
    guard let bundleID, let end = rules[bundleID] else { return false }
    return end > now
}

/// The rules that have not ended yet.
public func activeRules(_ rules: KeepOpenRules, now: Date) -> KeepOpenRules {
    rules.filter { $0.value > now }
}

/// The timed choices in each app's menu.
public enum KeepOpenTime: CaseIterable, Sendable {
    case oneHour, twoHours, fourHours, untilMidnight

    public var title: String {
        switch self {
        case .oneHour: "Keep Open for 1 Hour"
        case .twoHours: "Keep Open for 2 Hours"
        case .fourHours: "Keep Open for 4 Hours"
        case .untilMidnight: "Keep Open Until Midnight"
        }
    }

    /// When a rule made at `now` ends.
    public func end(from now: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .oneHour: now.addingTimeInterval(3_600)
        case .twoHours: now.addingTimeInterval(7_200)
        case .fourHours: now.addingTimeInterval(14_400)
        case .untilMidnight:
            calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        }
    }
}

/// A keep-open choice in an app's or a set's menu.
public enum KeepOpenChoice: Hashable, Sendable {
    case autoHide, keepOpen, untilQuit
    case timed(KeepOpenTime)

    public var title: String {
        switch self {
        case .autoHide: "Auto-Hide"
        case .keepOpen: "Keep Open"
        case .untilQuit: "Keep Open Until I Quit It"
        case .timed(let time): time.title
        }
    }

    /// Gives the apps this choice. An until-quit rule is Keep Open in `rules` plus the app in `untilQuit`; any other
    /// choice takes the app out of `untilQuit` (KEEP-08, KEEP-11). With `keepLonger`, an app whose current rule lasts
    /// longer keeps it (SET-04); Auto-Hide always applies (SET-05). Returns what changed (SET-13).
    @discardableResult
    public func apply(
        to bundleIDs: some Sequence<String>, rules: inout KeepOpenRules, untilQuit: inout Set<String>,
        keepLonger: Bool = false, now: Date, calendar: Calendar = .current
    ) -> KeepOpenChange {
        let end: Date? =
            switch self {
            case .autoHide: nil
            case .keepOpen, .untilQuit: .distantFuture
            case .timed(let time): time.end(from: now, calendar: calendar)
            }
        let length = RuleLength(end: end, untilQuit: self == .untilQuit, now: now)
        var change = KeepOpenChange()
        for id in bundleIDs {
            let before = RuleLength(end: rules[id], untilQuit: untilQuit.contains(id), now: now)
            if keepLonger, self != .autoHide, before > length {
                change.keptLonger += 1
                continue
            }
            rules[id] = end
            if self == .untilQuit { untilQuit.insert(id) } else { untilQuit.remove(id) }
            if before != length { change.changed += 1 }
        }
        return change
    }
}

/// What a choice changed: the apps whose rule changed, and the apps that kept a longer rule (SET-13).
public struct KeepOpenChange: Equatable, Sendable {
    public var changed = 0
    public var keptLonger = 0

    /// The note under a set's row after a choice, or nil when there is nothing to add (SET-13).
    public var setNote: String? {
        if changed == 0 { return "No change: each app already has this choice or a longer one." }
        return keptLonger == 0 ? nil : "\(appCount(keptLonger)) kept a longer choice."
    }
}

/// How long a rule lasts, to compare two rules (SET-04): Keep Open, then until quit, then the later end time.
private enum RuleLength: Comparable {
    case none
    case ends(Date)
    case untilQuit, keepOpen

    init(end: Date?, untilQuit: Bool, now: Date) {
        guard let end, end > now else {
            self = .none
            return
        }
        self = !isIndefinite(end) ? .ends(end) : untilQuit ? .untilQuit : .keepOpen
    }
}

/// Ends the until-quit rules of those `apps` that are not in `running`: every until-quit app at start-up (KEEP-10), and
/// the app that quit, with the bundle IDs of the apps that still run (KEEP-09). Other rules do not change.
public func endUntilQuit(
    of apps: some Sequence<String>, running: Set<String>, rules: inout KeepOpenRules,
    untilQuit: inout Set<String>
) {
    for id in untilQuit.intersection(apps).subtracting(running) {
        untilQuit.remove(id)
        rules[id] = nil
    }
}

/// The apps whose timed rule has ended (KEEP-12 to KEEP-14). Keep Open and until-quit rules never end.
public func endedRules(_ rules: KeepOpenRules, now: Date) -> [String] {
    rules.filter { $0.value <= now }.map(\.key)
}

/// True when an app whose timed rule has just ended hides now: it runs on screen behind the front app on the same
/// display, and Upfront hides on a switch (KEEP-12). Otherwise it stays until the next switch away (KEEP-13, KEEP-14).
public func hidesWhenRuleEnds(
    isRunning: Bool, isHidden: Bool, isFront: Bool, onSameDisplay: @autoclosure () -> Bool,
    isEnabled: Bool, hidesOnSwitch: Bool
) -> Bool {
    isEnabled && hidesOnSwitch && isRunning && !isHidden && !isFront && onSameDisplay()
}

/// A named group of apps that get a keep-open choice together (SET).
public struct KeepOpenSet: Codable, Hashable, Sendable {
    public let name: String
    public let bundleIDs: [String]

    /// A set of the apps kept open now (SET-01). Nil when the name is blank or no app is kept open: Save is disabled.
    public init?(name: String, rules: KeepOpenRules, now: Date) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleIDs = activeRules(rules, now: now).keys.sorted()
        guard !name.isEmpty, !bundleIDs.isEmpty else { return nil }
        self.init(name: name, bundleIDs: bundleIDs)
    }

    private init(name: String, bundleIDs: [String]) {
        self.name = name
        self.bundleIDs = bundleIDs
    }

    /// The set with the app added or removed (SET-11). A set that loses its last app stays (SET-12).
    public func including(_ bundleID: String, _ isIncluded: Bool) -> KeepOpenSet {
        var ids = Set(bundleIDs)
        if isIncluded { ids.insert(bundleID) } else { ids.remove(bundleID) }
        return KeepOpenSet(name: name, bundleIDs: ids.sorted())
    }

    /// What the set's row says: "All kept open", "3 of 10 kept open", "Auto-hide" (SET-09), or "No apps" (SET-12).
    public func status(rules: KeepOpenRules, now: Date) -> String {
        let kept = bundleIDs.count { isKeptOpen($0, rules: rules, now: now) }
        if bundleIDs.isEmpty { return "No apps" }
        if kept == bundleIDs.count { return "All kept open" }
        return kept == 0 ? "Auto-hide" : "\(kept) of \(bundleIDs.count) kept open"
    }
}

extension [KeepOpenSet] {
    /// The set with this name, case ignored, as Save matches it (SET-02).
    public func named(_ name: String) -> KeepOpenSet? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// Adds the set, or replaces the set with the same name, case ignored (SET-02).
    public mutating func save(_ set: KeepOpenSet) {
        if let index = firstIndex(where: { $0.name.caseInsensitiveCompare(set.name) == .orderedSame }) {
            self[index] = set
        } else {
            append(set)
        }
    }

    /// Removes the set. Keep-open rules do not change (SET-06).
    public mutating func delete(_ set: KeepOpenSet) {
        removeAll { $0.name == set.name }
    }
}

/// The windows to minimize. A switch away or an ended rule leaves the kept windows open (WINDOW-02, WINDOW-03,
/// WINDOW-08); a Dock click minimizes them all (WINDOW-05).
public func windowsToMinimize<Window>(_ windows: [Window], keepingKept: Bool, isKept: (Window) -> Bool) -> [Window] {
    keepingKept ? windows.filter { !isKept($0) } : windows
}

/// "1 app" or "3 apps".
public func appCount(_ count: Int) -> String {
    count == 1 ? "1 app" : "\(count) apps"
}

/// The panel's subtitle (PANEL-04).
public func keptOpenSummary(count: Int) -> String {
    count == 0 ? "Hides the app you switch away from." : "\(appCount(count)) kept open"
}

/// The panel's app sections, in the order given: apps kept open, running or not (PANEL-01), and the other running
/// apps (PANEL-02). An app that neither runs nor is kept open has nothing to hide, so it is in neither.
public func appSections<App>(
    _ apps: [App], id: (App) -> String, isRunning: (App) -> Bool, rules: KeepOpenRules, now: Date
) -> (kept: [App], others: [App]) {
    let kept = apps.filter { isKeptOpen(id($0), rules: rules, now: now) }
    let others = apps.filter { isRunning($0) && !isKeptOpen(id($0), rules: rules, now: now) }
    return (kept, others)
}

/// True when the name contains the filter text, case and accents ignored. An empty filter matches every name (PANEL-03).
public func nameMatches(_ name: String, filter: String) -> Bool {
    let filter = filter.trimmingCharacters(in: .whitespaces)
    return filter.isEmpty || name.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) != nil
}

/// What an app's row says: "Auto-hide", "Kept open", "Kept open until quit", or "Kept open · 52m left".
public func statusText(end: Date?, untilQuit: Bool = false, now: Date) -> String {
    guard let end, end > now else { return "Auto-hide" }
    if untilQuit { return "Kept open until quit" }
    if isIndefinite(end) { return "Kept open" }
    let minutes = Int((end.timeIntervalSince(now) / 60).rounded(.up))
    let hours = minutes / 60
    let rest = minutes % 60
    let left = hours == 0 ? "\(rest)m" : rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    return "Kept open · \(left) left"
}

/// True when a Dock icon is the icon of the given app. The icon's file URL decides when both are known:
/// some apps show another name in the Dock ("Visual Studio Code") than their own ("Code").
public func dockItemIsApp(itemURL: URL?, itemTitle: String?, appURL: URL?, appName: String?) -> Bool {
    if let itemURL, let appURL { return itemURL.standardizedFileURL == appURL.standardizedFileURL }
    return itemTitle != nil && itemTitle == appName
}

/// True when two windows are on the same display. With one display, they always are.
public func onSameDisplay(_ a: CGDirectDisplayID?, _ b: CGDirectDisplayID?, displayCount: Int) -> Bool {
    displayCount <= 1 || (a != nil && a == b)
}

// MARK: - Switch and Dock click

/// What Upfront does when an app comes to the front (SWITCH).
public enum SwitchStep: Equatable, Sendable {
    /// Upfront is off: forget the last app, so that turning Upfront on later hides nothing from before (SWITCH-06).
    case forgetLastApp
    /// Not a switch: the same app again, or system UI. The last app stays the last app (SWITCH-05).
    case ignore
    /// The new app becomes the last app, and nothing hides (SWITCH-02, SWITCH-07).
    case remember
    /// Hide the last app, then the new app becomes the last app (SWITCH-01).
    case hideLastApp
}

public func switchStep(
    isEnabled: Bool, hidesOnSwitch: Bool, isSameApp: Bool, isUserApp: Bool, hasLastApp: Bool, lastIsKeptOpen: Bool
) -> SwitchStep {
    guard isEnabled else { return .forgetLastApp }
    guard !isSameApp, isUserApp else { return .ignore }
    return hidesOnSwitch && hasLastApp && !lastIsKeptOpen ? .hideLastApp : .remember
}

/// Whether the last app hides after a switch. A display is nil while its app has no window.
/// With one display, both apps are on it, so the displays are not needed (SWITCH-01).
public enum SwitchHide: Equatable, Sendable { case hide, keep, checkAgain }

public func switchHide(
    newDisplay: CGDirectDisplayID?, lastDisplay: CGDirectDisplayID?, displayCount: Int, mayCheckAgain: Bool
) -> SwitchHide {
    guard displayCount > 1 else { return .hide }
    // An app that just started may have no window yet (SWITCH-04).
    if newDisplay == nil || lastDisplay == nil, mayCheckAgain { return .checkAgain }
    return onSameDisplay(newDisplay, lastDisplay, displayCount: displayCount) ? .hide : .keep  // SWITCH-03
}

/// True when a click on a Dock icon hides the front app. Keep-open rules do not apply: the click asks for it
/// (DOCK-02). The last two facts cost Accessibility calls, so they are read only when needed.
public func dockClickHides(
    isEnabled: Bool, hidesOnClick: Bool, frontIsUserApp: Bool,
    iconIsFrontApp: @autoclosure () -> Bool, hasWindowOnScreen: @autoclosure () -> Bool
) -> Bool {
    isEnabled && hidesOnClick && frontIsUserApp && iconIsFrontApp() && hasWindowOnScreen()
}
