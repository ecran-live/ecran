import Domain
import UIKit

/// Which way round the app may be shown, and the one place that asks
/// iOS to turn it.
///
/// **A play on an iPhone has the picture on its side**: a film is wider
/// than it is high, and a phone held upright would show it a third as
/// large. While a play has the screen the app is shown on its side
/// alone, either way round, and iOS is asked to turn it there at once.
///
/// **When the play is left the library is as the phone is held.** Every
/// way the app supports is allowed again, but iOS turns nothing back by
/// itself for that: an app it turned on its side stays there until the
/// phone itself is turned. So the app asks again: upright, unless the
/// phone is held on its side at that moment, where the library stays as
/// it is. How the phone is held is asked of iOS only while a play has
/// the screen.
///
/// **An iPad is not turned.** Its window is any shape beside another
/// app's, and iOS takes no such wish from an app whose window it may
/// size itself: the film is fitted in the window as it is.
///
/// SwiftUI has no word for any of this, so it is UIKit's: the app's
/// delegate (`AppDelegate`) answers iOS with `allowed`.
@MainActor
enum TheScreen {
    /// What iOS is told whenever it asks, and it asks again when it is
    /// told that the answer changed. An iPhone's own list (the app's
    /// `Info.plist`) leaves out the phone on its head, and iOS takes
    /// what both allow.
    private(set) static var allowed: UIInterfaceOrientationMask = .all

    /// `sideways`: a play has the screen. Else it is the library's again.
    static func isForAPlay(_ sideways: Bool, log: any EventLog) {
        let device = UIDevice.current
        guard device.userInterfaceIdiom == .phone else { return }
        // Where the play is left: on its side only if the phone is held so.
        let stays = !sideways && device.orientation.isLandscape
        if sideways { device.beginGeneratingDeviceOrientationNotifications() } else { device.endGeneratingDeviceOrientationNotifications() }
        allowed = sideways ? .landscape : .all
        let asked: UIInterfaceOrientationMask? = sideways ? .landscape : (stays ? nil : .portrait)
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            if let asked {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: asked)) { error in
                    log.note("screen: iOS did not turn the app: \(error.localizedDescription)")
                }
            }
        }
        log.note("screen: \(sideways ? "a play has it, on its side" : "the library has it again, \(stays ? "on its side as the phone is held" : "upright")")")
    }
}

/// The app's delegate, for the one thing SwiftUI's app has no word for:
/// which way round the app may be shown now.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        TheScreen.allowed
    }
}
