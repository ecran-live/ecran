import AVFoundation
import Domain
import MediaPlayer
import UIKit

/// The system around the player: held awake while a video plays, told
/// what is playing, and listened to.
///
/// mpv draws into a bare Metal layer and plays its sound through an audio
/// unit, so tvOS is told nothing about a video: without help the
/// screensaver covers it, and an early run found the box asleep 25 min
/// 40 s into two plays. The sleep was not reproduced afterwards, with
/// these measures or without: they are insurance, not a proven
/// fix. All three of the rig's are on:
///
/// - the idle-timer flag follows the play (held while playing, released
///   on a pause by the user and at the end) and is read once a second:
///   found off, it is set again, with a note;
/// - it is also switched off and on every 30 s, the one workaround in
///   Apple's forums for a tvOS that stops honouring it;
/// - the app registers as the system's Now Playing app with a **video**
///   that is playing, and hears the system's play and pause commands.
///
/// Every lifecycle change, audio interruption and route change is passed
/// on for the log: if the box still goes down, their order says who
/// started it.
@MainActor
final class SystemPlaybackHost: PlaybackHost {
    static let pokeEvery: TimeInterval = 30
    /// The system works the elapsed time out from the rate; a stall or a
    /// seek makes that drift, so the info is sent again this often.
    static let infoEvery: TimeInterval = 10

    private var onEvent: (@MainActor (SystemEvent) -> Void)?
    private var title = ""
    private var observers: [NSObjectProtocol] = []
    private var commandTargets: [(MPRemoteCommand, Any)] = []
    private var clock: Timer?
    private var started = false
    private var holding = true
    private var position = 0.0
    private var duration = 0.0
    private var lastPoke = Date()
    private var lastInfo = Date.distantPast
    private var resets = 0

    func begin(title: String, onEvent: @escaping @MainActor (SystemEvent) -> Void) {
        guard !started else { return }
        started = true
        self.title = title
        self.onEvent = onEvent
        UIApplication.shared.isIdleTimerDisabled = true
        onEvent(.note("keep-awake: idle timer disabled · audio route \(Self.route)"))
        observe()
        registerCommands()
        sendInfo()
        let clock = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(clock, forMode: .common)
        self.clock = clock
    }

    func update(holding: Bool, position: Double, duration: Double) {
        self.position = position
        self.duration = duration
        let changed = holding != self.holding
        self.holding = holding
        guard started else { return }
        if changed {
            UIApplication.shared.isIdleTimerDisabled = holding
            onEvent?(.note("keep-awake: idle timer \(holding ? "disabled (playing)" : "enabled (paused, at the end, or failed)")"))
        }
        sendInfo()
    }

    func end() {
        guard started else { return }
        started = false
        clock?.invalidate()
        clock = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        for (command, target) in commandTargets { command.removeTarget(target) }
        commandTargets = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        UIApplication.shared.isIdleTimerDisabled = false
        if resets > 0 { onEvent?(.note("keep-awake: the idle timer flag was found off \(resets) time(s) during the play")) }
        onEvent = nil
    }

    // MARK: the clock

    private func tick() {
        let app = UIApplication.shared
        if holding {
            if !app.isIdleTimerDisabled {
                resets += 1
                onEvent?(.note("keep-awake: the idle timer flag was found OFF while playing (#\(resets)); set again"))
                app.isIdleTimerDisabled = true
                lastPoke = Date()
            } else if Date().timeIntervalSince(lastPoke) >= Self.pokeEvery {
                app.isIdleTimerDisabled = false
                app.isIdleTimerDisabled = true
                lastPoke = Date()
            }
        }
        if Date().timeIntervalSince(lastInfo) >= Self.infoEvery { sendInfo() }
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
                // A pause nobody pressed (the box going to sleep, the TV
                // set over HDMI-CEC, a phone) arrives here, not as a press.
                MainActor.assumeIsolated { self?.onEvent?(.command(what)) }
                return .success
            }
            commandTargets.append((command, target))
        }
    }

    // MARK: what the system does to the app

    private func observe() {
        let center = NotificationCenter.default
        func on(_ name: Notification.Name, _ object: AnyObject? = nil, _ event: @escaping @MainActor (Notification) -> SystemEvent) {
            observers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] notification in
                // Read here, on the main queue it was delivered to.
                let reasons = Reasons(notification)
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.onEvent?(event(reasons.notification))
                }
            })
        }
        on(UIApplication.willResignActiveNotification) { _ in .active(false) }
        on(UIApplication.didBecomeActiveNotification) { _ in .active(true) }
        on(UIApplication.didEnterBackgroundNotification) { _ in .inFront(false) }
        on(UIApplication.willEnterForegroundNotification) { _ in .inFront(true) }
        on(UIApplication.willTerminateNotification) { _ in .note("the app will terminate") }
        on(UIApplication.didReceiveMemoryWarningNotification) { _ in .note("memory warning") }
        let session = AVAudioSession.sharedInstance()
        on(AVAudioSession.interruptionNotification, session) { n in
            let type = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let reason = (n.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt).map { " reason \($0)" } ?? ""
            return .note("audio interruption \(type == .began ? "began" : type == .ended ? "ended" : "?")\(reason)")
        }
        on(AVAudioSession.routeChangeNotification, session) { n in
            let reason = (n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt) ?? 0
            return .note("audio route changed (reason \(reason): \(Self.routeReason(reason))) → \(Self.route)")
        }
        on(AVAudioSession.mediaServicesWereLostNotification, session) { _ in .note("media services were lost") }
        on(AVAudioSession.mediaServicesWereResetNotification, session) { _ in .note("media services were reset") }
    }

    /// A notification, carried across to the main actor's closure.
    private struct Reasons: @unchecked Sendable {
        let notification: Notification
        init(_ notification: Notification) { self.notification = notification }
    }

    /// Where the sound goes, e.g. `HDMI "LG TV"`. A TV set that switches
    /// itself off changes this before the box does anything.
    private static var route: String {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        if outputs.isEmpty { return "no output" }
        return outputs.map { "\($0.portType.rawValue) \"\($0.portName)\"" }.joined(separator: ", ")
    }

    private static func routeReason(_ raw: UInt) -> String {
        switch AVAudioSession.RouteChangeReason(rawValue: raw) {
        case .newDeviceAvailable: return "new device"
        case .oldDeviceUnavailable: return "old device unavailable"
        case .categoryChange: return "category change"
        case .override: return "override"
        case .wakeFromSleep: return "wake from sleep"
        case .noSuitableRouteForCategory: return "no suitable route"
        case .routeConfigurationChange: return "route configuration change"
        default: return "unknown"
        }
    }
}
