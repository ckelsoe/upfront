/// The keys of the app's settings in UserDefaults.
enum SettingsKey {
    /// Upfront hides apps (Bool).
    static let isEnabled = "isEnabled"
    /// Hide the previous app when you switch apps (Bool).
    static let hideOnSwitch = "hideOnSwitch"
    /// Hide the front app when you click its Dock icon (Bool).
    static let hideOnReClick = "hideOnReClick"
    /// Minimize windows into the Dock instead of hiding the app (Bool).
    static let useMinimize = "useMinimize"
    /// Keep-open rules ([String: Date]).
    static let keepOpen = "keepOpen"
    /// Apps kept open until they quit ([String] of bundle IDs). Each also has a Keep Open rule in `keepOpen`.
    static let untilQuit = "untilQuit"
    /// Saved sets of apps (JSON Data of [KeepOpenSet]).
    static let sets = "sets"
    /// Set once the login item was added at the first launch (Bool).
    static let didRegisterLoginItem = "didRegisterLoginItem"
    /// Set once WinDock's "Never auto-hide" list was copied (Bool).
    static let didImportWinDock = "didImportWinDock"

    // The defaults. Each @AppStorage of these keys uses the same constant.
    static let isEnabledDefault = true
    static let hideOnSwitchDefault = true
    static let hideOnReClickDefault = true
    static let useMinimizeDefault = false

    static let defaults: [String: Any] = [
        isEnabled: isEnabledDefault, hideOnSwitch: hideOnSwitchDefault, hideOnReClick: hideOnReClickDefault,
        useMinimize: useMinimizeDefault,
    ]
}
