import CoreGraphics
import Foundation

/// Apps that stay open when you switch away from them: bundle ID to the time the rule ends.
/// `Date.distantFuture` keeps the app open until you change it.
public typealias KeepOpenRules = [String: Date]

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

/// What an app's row says: "Auto-hide", "Kept open", or "Kept open · 52m left".
public func statusText(end: Date?, now: Date) -> String {
    guard let end, end > now else { return "Auto-hide" }
    // A rule more than a year out is a "Keep Open" rule (Date.distantFuture).
    if end.timeIntervalSince(now) > 365 * 86_400 { return "Kept open" }
    let minutes = Int((end.timeIntervalSince(now) / 60).rounded(.up))
    let hours = minutes / 60, rest = minutes % 60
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
