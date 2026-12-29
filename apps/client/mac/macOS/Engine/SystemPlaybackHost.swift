import Domain
import Foundation
import MediaPlayer

/// The Mac around the player: its screen kept awake while a film plays,
/// told what is playing, and listened to.
///
/// mpv draws into a bare Metal layer and plays its sound itself, so
/// macOS is told nothing about a film: without help the screen dims and
/// sleeps over it, and the keyboard's own play and pause key goes
/// elsewhere.
///
/// - While it plays, the app holds an activity that keeps the display
///   from sleeping; a pause gives it back, and the Mac sleeps as it would.
/// - The app is the Mac's "Now Playing", with a film's name, where it is
///   and how long: the keyboard's play and pause key, a headset's, and
///   the menu bar's Now Playing reach the play through it.
///
/// Another window in front changes nothing: the film plays on behind it.
@MainActor
final class SystemPlaybackHost: PlaybackHost {
    /// The system works the elapsed time out from the rate; a stall or a
    /// seek makes that drift, so what is playing is said again this often.
    static let infoEvery: TimeInterval = 10

    private var onEvent: (@MainActor (SystemEvent) -> Void)?
    private var title = ""
    private var commandTargets: [(MPRemoteCommand, Any)] = []
    private var awake: (any NSObjectProtocol)?
    private var started = false
    private var holding = true
    private var position = 0.0
    private var duration = 0.0
    private var lastInfo = Date.distantPast

    func begin(title: String, onEvent: @escaping @MainActor (SystemEvent) -> Void) {
        guard !started else { return }
        started = true
        self.title = title
        self.onEvent = onEvent
        keepAwake(true)
        onEvent(.note("keep-awake: the display is held awake while this plays"))
        registerCommands()
        sendInfo()
    }

    func update(holding: Bool, position: Double, duration: Double) {
        let moved = abs(position - self.position) > 2 || duration != self.duration
        self.position = position
        self.duration = duration
        let changed = holding != self.holding
        self.holding = holding
        guard started else { return }
        if changed {
            keepAwake(holding)
            onEvent?(.note("keep-awake: the display is \(holding ? "held awake (playing)" : "left to sleep (paused, at the end, or failed)")"))
        }
        if changed || moved || Date().timeIntervalSince(lastInfo) >= Self.infoEvery { sendInfo() }
    }

    func end() {
        guard started else { return }
        started = false
        for (command, target) in commandTargets { command.removeTarget(target) }
        commandTargets = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        keepAwake(false)
        onEvent = nil
    }

    // MARK: awake

    private func keepAwake(_ holds: Bool) {
        if holds, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated], reason: "A film is playing")
        } else if !holds, let held = awake {
            ProcessInfo.processInfo.endActivity(held)
            awake = nil
        }
    }

    // MARK: Now Playing

    private func sendInfo() {
        lastInfo = Date()
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: holding ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = holding ? .playing : .paused
    }

    private func registerCommands() {
        let center = MPRemoteCommandCenter.shared()
        let wanted: [(MPRemoteCommand, SystemCommand)] = [
            (center.playCommand, .play), (center.pauseCommand, .pause), (center.togglePlayPauseCommand, .toggle),
        ]
        for (command, what) in wanted {
            command.isEnabled = true
            let target = command.addTarget { [weak self] _ in
                // A pause nobody clicked (the keyboard's key, a headset's)
                // arrives here, not as a press in the window.
                MainActor.assumeIsolated { self?.onEvent?(.command(what)) }
                return .success
            }
            commandTargets.append((command, target))
        }
    }
}
