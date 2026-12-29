import AppKit

/// The app's one window, for what SwiftUI has no word for: whether it
/// is in full screen, and going there and back from a key, a double
/// click or a menu's item (the system's own full screen, in a Space of
/// its own); keeping a film's shape while one plays; its three
/// buttons going with the player's bar; and the pointer going with it,
/// until it next moves.
@MainActor
enum TheWindow {
    private static var window: NSWindow? { NSApp.mainWindow ?? NSApp.keyWindow }

    static var isFullScreen: Bool { window?.styleMask.contains(.fullScreen) ?? false }

    /// `by`: what asked for it, for the log: a key, a double click.
    static func toggleFullScreen(by what: String) {
        guard let window else { return }
        Dependencies.eventLog.note("window: \(isFullScreen ? "out of" : "into") full screen, by \(what)")
        window.toggleFullScreen(nil)
    }

    /// While a film plays the window keeps the film's shape, its width
    /// over its height, however its size is changed, and takes that
    /// shape now: as wide as it is, its top where it was, and no larger
    /// than the screen shows or smaller than the app's pages need. Nil:
    /// the window is any shape again, at the size it has.
    static func hold(to shape: Double?) {
        guard let window else { return }
        guard let shape, shape > 0 else {
            window.contentResizeIncrements = NSSize(width: 1, height: 1)
            return
        }
        window.contentAspectRatio = NSSize(width: shape, height: 1)
        guard !isFullScreen else { return }
        let frame = window.frame
        let content = window.contentRect(forFrameRect: frame)
        let around = NSSize(width: frame.width - content.width, height: frame.height - content.height)
        var size = NSSize(width: content.width, height: content.width / shape)
        let least = window.contentMinSize
        if size.height < least.height { size = NSSize(width: least.height * shape, height: least.height) }
        if let shows = window.screen?.visibleFrame.size {
            if size.width + around.width > shows.width {
                size = NSSize(width: shows.width - around.width, height: (shows.width - around.width) / shape)
            }
            if size.height + around.height > shows.height {
                size = NSSize(width: (shows.height - around.height) * shape, height: shows.height - around.height)
            }
        }
        let held = NSRect(x: frame.minX, y: frame.maxY - size.height - around.height,
                          width: size.width + around.width, height: size.height + around.height)
        if abs(held.width - frame.width) > 0.5 || abs(held.height - frame.height) > 0.5 {
            Dependencies.eventLog.note("window: held to the film's shape, \(Int(size.width)) by \(Int(size.height))")
            window.setFrame(held, display: true, animate: true)
        }
    }

    /// The window's three buttons, there or faded away: they go with
    /// the player's bar and come back with it.
    static func showButtons(_ shown: Bool) {
        guard let window else { return }
        for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(kind)?.animator().alphaValue = shown ? 1 : 0
        }
    }

    /// The pointer gone until it next moves: what the player asks for
    /// when its bar goes. Only where the app is in front and the pointer
    /// rests over this window: one that is over another app's window, or
    /// anywhere else on the screen, is somebody else's and is left
    /// alone. The system brings the pointer back at its first move,
    /// wherever that is, so nothing here has to, and nothing here can
    /// leave it hidden.
    static func hidePointerUntilItMoves() {
        guard NSApp.isActive, let window, let content = window.contentView,
              content.bounds.contains(content.convert(window.mouseLocationOutsideOfEventStream, from: nil))
        else { return }
        NSCursor.setHiddenUntilMouseMoves(true)
    }
}
