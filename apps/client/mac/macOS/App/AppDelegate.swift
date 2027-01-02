import AppKit

/// What AppKit tells the app and SwiftUI has no word for: that it is
/// asked to quit, in time to answer "not yet"; and that it is in front
/// again, whichever window is. It decides nothing: each is handed to the
/// composition root.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// The composition root, which the entry point hands over as it is
    /// made: SwiftUI makes this object itself.
    @MainActor static var root: Dependencies?

    /// The app is in front again: the update feed is asked where its time
    /// has come.
    func applicationDidBecomeActive(_ notification: Notification) {
        guard let root = Self.root else { return }
        Task { await root.updates.tick() }
    }

    /// The app is quit. Where a newer version is installed at a quit, the
    /// quit waits until the installer has answered: the system ends the
    /// installer with the app, so an app that ended at once would have
    /// handed its newer version to nobody.
    ///
    /// **The quit is answered through the run loop, never through the
    /// main actor.** While a quit waits, AppKit runs the run loop inside
    /// the call that asked; where that call came from a block of the main
    /// queue (a press that went through a task), the queue runs nothing
    /// more, and an answer that needed it would never come.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let root = Self.root else { return .terminateNow }
        let waits = root.installAtQuit {
            RunLoop.main.perform(inModes: [.common]) {
                MainActor.assumeIsolated { NSApp.reply(toApplicationShouldTerminate: true) }
            }
            CFRunLoopWakeUp(CFRunLoopGetMain())
        }
        return waits ? .terminateLater : .terminateNow
    }
}
