import Foundation
import ServiceManagement

/// Whether the app opens when its person signs in. The system keeps it, and
/// shows it under Login Items, where it can be switched off as well.
@MainActor
struct AtSignIn {
    private static let settled = "at-sign-in-settled"

    var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// The first time the app is opened it is set to open at sign-in: a
    /// server that is gone after a restart is a server that broke. After
    /// that it is as its person left it.
    func settle() -> Bool {
        if !UserDefaults.standard.bool(forKey: Self.settled) {
            UserDefaults.standard.set(true, forKey: Self.settled)
            try? SMAppService.mainApp.register()
        }
        return isOn
    }

    /// Switches it. Where the system wants its person's word first, its
    /// own settings are opened at the place.
    func turn() -> Bool {
        if isOn {
            try? SMAppService.mainApp.unregister()
        } else {
            try? SMAppService.mainApp.register()
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
        return isOn
    }
}
