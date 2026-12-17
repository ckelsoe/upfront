import Observation
import Sparkle

/// Checks for and installs new versions with Sparkle. The feed and the public key are in Info.plist.
@Observable
final class Updates: NSObject, SPUStandardUserDriverDelegate {
    /// False only while Sparkle works in the background with no window. While its window shows, a check brings that
    /// window forward (UPDATE-01).
    private(set) var canCheckForUpdates = false
    /// Sparkle's own settings, mirrored so the switches also show the answers to Sparkle's question (UPDATE-03,
    /// UPDATE-04, UPDATE-07). Sparkle keeps them in Upfront's preferences.
    private(set) var automaticallyChecks = false
    private(set) var automaticallyInstalls = false
    /// Sparkle allows automatic install only while automatic checks are on.
    private(set) var allowsAutomaticInstall = false
    /// The version a scheduled check found, until the person looks at it (UPDATE-05, UPDATE-08).
    private(set) var waitingVersion: String?

    @ObservationIgnored private var controller: SPUStandardUpdaterController!
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []

    override init() {
        super.init()
        // The controller holds its delegate weakly, so self must exist before it.
        controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
        let updater = controller.updater
        // Sparkle changes one setting when another changes, so each change reads them all.
        let keyPaths: [KeyPath<SPUUpdater, Bool>] = [
            \.canCheckForUpdates, \.automaticallyChecksForUpdates, \.automaticallyDownloadsUpdates,
            \.allowsAutomaticUpdates,
        ]
        observations = keyPaths.map {
            updater.observe($0, options: [.initial]) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.readSettings() }
            }
        }
    }

    private func readSettings() {
        let updater = controller.updater
        canCheckForUpdates = updater.canCheckForUpdates
        automaticallyChecks = updater.automaticallyChecksForUpdates
        automaticallyInstalls = updater.automaticallyDownloadsUpdates
        allowsAutomaticInstall = updater.allowsAutomaticUpdates
    }

    func setAutomaticallyChecks(_ isOn: Bool) {
        controller.updater.automaticallyChecksForUpdates = isOn
    }

    func setAutomaticallyInstalls(_ isOn: Bool) {
        controller.updater.automaticallyDownloadsUpdates = isOn
    }

    /// A check the person starts, or Show for a waiting update: Sparkle's window comes to the front (UPDATE-01,
    /// UPDATE-02, UPDATE-08).
    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    // MARK: Gentle reminders: a scheduled update waits behind other windows, so the menu bar icon and the panel point
    // to it (UPDATE-05).

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
    ) {
        if !state.userInitiated {
            waitingVersion = update.displayVersionString
        }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        waitingVersion = nil
    }

    func standardUserDriverWillFinishUpdateSession() {
        waitingVersion = nil
    }
}
