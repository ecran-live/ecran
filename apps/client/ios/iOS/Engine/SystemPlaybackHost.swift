import AVFoundation
import Domain
import MediaPlayer
import UIKit

/// The iPhone or the iPad around the player: its screen kept awake
/// while a film plays, told what is playing, and listened to.
///
/// mpv draws into a bare Metal layer and plays its sound itself, so iOS
/// is told nothing about a film: without help the screen dims and locks
/// over it, and a headset's button goes elsewhere.
///
/// - While it plays, the screen does not dim or lock by itself; a pause
///   gives that back, and the device sleeps as it would.
/// - **The sound is said to be a film's** (`.playback`, `.moviePlayback`)
///   before mpv opens its output: a film is heard with an iPhone's
///   switch on silent, as it is in every player, and another app's
///   music ends when a film begins. Said by the app itself, so that it
///   does not hang on what mpv's own output asks for.
/// - The app is the device's "Now Playing", with a film's name, where
///   it is and how long: a headset's button and Control Centre reach
///   the play through it, while the app is in front.
/// - **A call pauses the play, and so does a headset that is pulled out
///   or gone**: what takes the sound away from the play is told as a
///   pause nobody tapped. Nothing starts again by itself when the call
///   is over: whoever is back taps Play.
/// - The app leaving the front and coming back is passed on, and the
///   play's model pauses on the first: under a locked screen, or behind
///   another app, nothing plays that nobody sees.
@MainActor
final class SystemPlaybackHost: PlaybackHost {
    /// The system works the elapsed time out from the rate; a stall or a
    /// seek makes that drift, so what is playing is said again this often.
    static let infoEvery: TimeInterval = 10

    private var onEvent: (@MainActor (SystemEvent) -> Void)?
    private var title = ""
    private var observers: [NSObjectProtocol] = []
    private var commandTargets: [(MPRemoteCommand, Any)] = []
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
        UIApplication.shared.isIdleTimerDisabled = true
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        } catch {
            onEvent(.note("sound: iOS did not take a film's kind of sound: \(error.localizedDescription)"))
        }
        onEvent(.note("keep-awake: the screen is held awake while this plays · the sound goes to \(Self.route)"))
        observe()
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
            UIApplication.shared.isIdleTimerDisabled = holding
            onEvent?(.note("keep-awake: the screen is \(holding ? "held awake (playing)" : "left to sleep (paused, at the end, or failed)")"))
        }
        if changed || moved || Date().timeIntervalSince(lastInfo) >= Self.infoEvery { sendInfo() }
    }

    func end() {
        guard started else { return }
        started = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        for (command, target) in commandTargets { command.removeTarget(target) }
        commandTargets = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        UIApplication.shared.isIdleTimerDisabled = false
        onEvent = nil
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
                // A pause nobody tapped (a headset's button, Control
                // Centre) arrives here, not as a tap on the page.
                MainActor.assumeIsolated { self?.onEvent?(.command(what)) }
                return .success
            }
            commandTargets.append((command, target))
        }
    }

    // MARK: what the system does to the app

    private func observe() {
        let center = NotificationCenter.default
        func on(_ name: Notification.Name, _ object: AnyObject? = nil, _ events: @escaping @MainActor (Notification) -> [SystemEvent]) {
            observers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] notification in
                // Read here, on the main queue it was delivered to.
                let carried = Carried(notification)
                MainActor.assumeIsolated {
                    guard let self else { return }
                    for event in events(carried.notification) { self.onEvent?(event) }
                }
            })
        }
        on(UIApplication.willResignActiveNotification) { _ in [.active(false)] }
        on(UIApplication.didBecomeActiveNotification) { _ in [.active(true)] }
        on(UIApplication.didEnterBackgroundNotification) { _ in [.inFront(false)] }
        on(UIApplication.willEnterForegroundNotification) { _ in [.inFront(true)] }
        on(UIApplication.willTerminateNotification) { _ in [.note("the app will terminate")] }
        on(UIApplication.didReceiveMemoryWarningNotification) { _ in [.note("memory warning")] }
        let session = AVAudioSession.sharedInstance()
        on(AVAudioSession.interruptionNotification, session) { n in
            let type = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            // A call, an alarm, another app's sound: the play has lost
            // its sound, and is paused. Its end starts nothing.
            return type == .began ? [.note("the sound was taken away (a call, an alarm, another app): the play is paused"), .command(.pause)]
                : [.note("the sound is the app's again: nothing is started by itself")]
        }
        on(AVAudioSession.routeChangeNotification, session) { n in
            let reason = (n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            let note = SystemEvent.note("the sound now goes to \(Self.route) (\(Self.words(reason)))")
            // A headset pulled out or gone: the film does not go on aloud
            // from the device's own speaker.
            return reason == .oldDeviceUnavailable ? [note, .command(.pause)] : [note]
        }
        on(AVAudioSession.mediaServicesWereLostNotification, session) { _ in [.note("media services were lost")] }
        on(AVAudioSession.mediaServicesWereResetNotification, session) { _ in [.note("media services were reset")] }
    }

    /// A notification, carried across to the main actor's closure.
    private struct Carried: @unchecked Sendable {
        let notification: Notification
        init(_ notification: Notification) { self.notification = notification }
    }

    /// Where the sound goes: the kind of each output, as iOS names it
    /// ("Speaker", "Headphones"). Never a headset's own name, which is
    /// its owner's word.
    private static var route: String {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        if outputs.isEmpty { return "no output" }
        return outputs.map(\.portType.rawValue).joined(separator: ", ")
    }

    private static func words(_ reason: AVAudioSession.RouteChangeReason?) -> String {
        switch reason {
        case .newDeviceAvailable: return "a new output"
        case .oldDeviceUnavailable: return "the output that was used is gone"
        case .categoryChange: return "the kind of sound changed"
        case .override: return "overridden"
        case .wakeFromSleep: return "woken from sleep"
        case .noSuitableRouteForCategory: return "no output for this kind of sound"
        case .routeConfigurationChange: return "the output was set up anew"
        default: return "unknown"
        }
    }
}
