import AppKit
import ApplicationServices
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Environment(Engine.self) private var engine
    @Environment(Updates.self) private var updates
    @AppStorage(SettingsKey.hideOnSwitch) private var hideOnSwitch = true
    @AppStorage(SettingsKey.hideOnReClick) private var hideOnReClick = true
    @AppStorage(SettingsKey.useMinimize) private var useMinimize = false
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var intoAppIcon = minimizesIntoAppIcon

    var body: some View {
        Form {
            Section {
                Toggle("Hide the previous app when you switch apps", isOn: $hideOnSwitch)
                Toggle("Hide the front app when you click its Dock icon", isOn: $hideOnReClick)
                Picker("Hide method", selection: $useMinimize) {
                    Text("Hide the app (like ⌘H)").tag(false)
                    Text("Minimize its windows into the Dock").tag(true)
                }
                if useMinimize && !intoAppIcon {
                    LabeledContent {
                        Button("Turn On") {
                            turnOnMinimizeIntoAppIcon()
                            intoAppIcon = minimizesIntoAppIcon
                        }
                    } label: {
                        Text("Minimize windows into application icon is off")
                        Text(
                            "Without it, minimized windows collect at the right end of the Dock. Turning it on restarts the Dock."
                        )
                    }
                }
            } footer: {
                Text(
                    "Upfront hides the previous app only when the new app is on the same display. To keep an app open, click the Upfront icon in the menu bar."
                )
            }
            Section {
                Toggle(
                    "Start at login",
                    isOn: Binding(
                        get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                        // A closure, not a method reference: Swift 6.3 (CodeQL's compiler) crashes on that thunk.
                        set: { setStartAtLogin($0) }))
                if loginStatus == .requiresApproval {
                    Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
                if let loginError {
                    Text(loginError).foregroundStyle(.red)
                }
                LabeledContent("Accessibility permission") {
                    if engine.isTrusted {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Allow…", action: requestAccessibility)
                    }
                }
            }
            Section {
                LabeledContent("Version") {
                    HStack {
                        Text(version)
                        Button("Check for Updates…") { updates.checkForUpdates() }
                            .disabled(!updates.canCheckForUpdates)
                    }
                }
                // Closures, as for Start at login above.
                Toggle(
                    "Check for updates automatically",
                    isOn: Binding(get: { updates.automaticallyChecks }, set: { updates.setAutomaticallyChecks($0) }))
                Toggle(
                    "Download and install updates automatically",
                    isOn: Binding(get: { updates.automaticallyInstalls }, set: { updates.setAutomaticallyInstalls($0) })
                )
                .disabled(!updates.allowsAutomaticInstall)
                Button("Quit Upfront") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
        .task {
            // These can change in System Settings while this window is open; the task ends when it closes.
            while !Task.isCancelled {
                loginStatus = SMAppService.mainApp.status
                intoAppIcon = minimizesIntoAppIcon
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        return "\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))"
    }

    private func setStartAtLogin(_ isOn: Bool) {
        do {
            if isOn {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        loginStatus = SMAppService.mainApp.status
    }
}
