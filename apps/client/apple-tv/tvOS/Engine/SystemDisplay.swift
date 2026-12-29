import AVKit
import CoreMedia
import Domain
import UIKit

/// The TV set behind the Apple TV, asked through tvOS (`AVDisplayManager`)
/// to show a play at the file's own rate, and given back after it. tvOS
/// switches the set only where its own setting allows it (Settings >
/// Video and Audio > Match Content), and chooses the mode itself: the
/// app says what the picture is, never a mode.
///
/// How others do it was looked up first: the players
/// that hold the start until the set has switched wait for tvOS's
/// start notification for half a second, then for its end notification
/// for eight, then a moment more; the flag tvOS keeps beside them lags
/// both and is read only for a switch already under way.
///
/// **The set is left at the film's rate while the app's pages show**
/// (switching it back showed a dark screen for two to three seconds
/// on the way out of every play): a play that is left changes nothing
/// on the set, so its page is there at once, and a play of the same
/// rate begun after it has no dark either. The pages move at the
/// film's rate meanwhile.
/// tvOS itself switches the set back when the app is left for the
/// Apple TV's home screen (the app's wish holds for its own window);
/// the wish is dropped then, unless a play is waiting there paused, so
/// that the app opened again later shows its pages without a switch.
@MainActor
final class SystemDisplay: DisplayMatching {
    /// A switch that has not begun by now is not coming.
    static let beginsWithin: TimeInterval = 0.5
    /// A switch that is not over by now is waited for no longer: most
    /// sets take one to three seconds, a projector or a receiver more.
    static let endsWithin: TimeInterval = 8
    /// After a set says it has switched, its picture is not there at once.
    static let settles: TimeInterval = 0.2
    /// What the set was last asked for and still shows; nil: the mode
    /// tvOS shows menus in.
    private var asked: DisplayRequest?
    /// A play has the set: it asked, and is not over.
    private var aPlayHasIt = false

    /// The app's windows this moment, and the one tvOS is asked
    /// through: the key one, or the first where none is key.
    private var screen: (scenes: Int, windows: [UIWindow], asked: UIWindow?) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows)
        return (scenes.count, windows, windows.first(where: \.isKeyWindow) ?? windows.first)
    }

    /// tvOS's manager for the screen the app is on. Nil before the app
    /// has a window.
    private var manager: AVDisplayManager? { screen.asked?.avDisplayManager }

    var standing: DisplayStanding {
        let screen = screen
        let allowing = screen.windows.filter(\.avDisplayManager.isDisplayCriteriaMatchingEnabled).count
        guard let asked = screen.asked else {
            return DisplayStanding(permission: .noScreen, scenes: screen.scenes, windows: 0, throughKeyWindow: false, windowsAllowing: 0)
        }
        return DisplayStanding(permission: asked.avDisplayManager.isDisplayCriteriaMatchingEnabled ? .allowed : .off,
                               scenes: screen.scenes, windows: screen.windows.count,
                               throughKeyWindow: asked.isKeyWindow, windowsAllowing: allowing)
    }

    func match(_ request: DisplayRequest) async -> DisplayAnswer {
        guard let manager else { return .noScreen }
        guard manager.isDisplayCriteriaMatchingEnabled else { return .notAllowed }
        aPlayHasIt = true
        if asked == request { return .asItWas }
        guard let criteria = Self.criteria(for: request) else { return .noSwitch }
        let watch = Watch(alreadySwitching: manager.isDisplayModeSwitchInProgress)
        defer { watch.end() }
        let began = Date()
        manager.preferredDisplayCriteria = criteria
        asked = request
        guard await watch.waits(for: \.hasBegun, within: Self.beginsWithin) else { return .noSwitch }
        let isOver = await watch.waits(for: \.isOver, within: Self.endsWithin)
        if isOver { try? await Task.sleep(for: .seconds(Self.settles)) }
        let seconds = Date().timeIntervalSince(began)
        return isOver ? .switched(seconds: seconds) : .notOver(seconds: seconds)
    }

    /// The play is over. The set stays as it is: the page under the
    /// play shows at once, at the film's rate.
    func release(anotherFollows: Bool) {
        aPlayHasIt = false
    }

    /// The app was left for the Apple TV's home screen, which tvOS
    /// shows in its own mode whatever the app wished. With no play
    /// waiting in the app, the wish is dropped: the app opened again
    /// shows its pages in tvOS's mode, with no switch on the way in.
    func appWasLeft() {
        giveBack()
    }

    /// The set goes back to the mode tvOS shows menus in, unless a
    /// play has it: when the app is left, and when somebody turns the
    /// app's setting off while the set is still at a film's rate.
    func giveBack() {
        guard !aPlayHasIt, asked != nil else { return }
        // Nil: the mode tvOS shows menus in.
        manager?.preferredDisplayCriteria = nil
        asked = nil
    }

    /// What tvOS is told the picture is. It takes a rate and a
    /// description of the picture's format, of which it reads the
    /// range; the size and the codec written here are any, since no
    /// mode is chosen by them.
    private static func criteria(for request: DisplayRequest) -> AVDisplayCriteria? {
        let colour: (transfer: CFString, primaries: CFString, matrix: CFString)
        switch request.range {
        case .standard:
            colour = (kCMFormatDescriptionTransferFunction_ITU_R_709_2, kCMFormatDescriptionColorPrimaries_ITU_R_709_2,
                      kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2)
        case .hdr10, .dolbyVision:
            colour = (kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ, kCMFormatDescriptionColorPrimaries_ITU_R_2020,
                      kCMFormatDescriptionYCbCrMatrix_ITU_R_2020)
        case .hlg:
            colour = (kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG, kCMFormatDescriptionColorPrimaries_ITU_R_2020,
                      kCMFormatDescriptionYCbCrMatrix_ITU_R_2020)
        }
        let extensions: [CFString: Any] = [
            kCMFormatDescriptionExtension_TransferFunction: colour.transfer,
            kCMFormatDescriptionExtension_ColorPrimaries: colour.primaries,
            kCMFormatDescriptionExtension_YCbCrMatrix: colour.matrix,
        ]
        var description: CMFormatDescription?
        let status = CMVideoFormatDescriptionCreate(allocator: kCFAllocatorDefault, codecType: kCMVideoCodecType_H264,
                                                    width: 1920, height: 1080, extensions: extensions as CFDictionary,
                                                    formatDescriptionOut: &description)
        guard status == noErr, let description else { return nil }
        return AVDisplayCriteria(refreshRate: Float(request.hertz), formatDescription: description)
    }

    /// One asking's ear for tvOS's two notifications.
    @MainActor
    private final class Watch {
        private(set) var hasBegun: Bool
        private(set) var isOver = false
        private var observers: [NSObjectProtocol] = []

        init(alreadySwitching: Bool) {
            hasBegun = alreadySwitching
            let center = NotificationCenter.default
            observers.append(center.addObserver(forName: .AVDisplayManagerModeSwitchStart, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.hasBegun = true }
            })
            observers.append(center.addObserver(forName: .AVDisplayManagerModeSwitchEnd, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.isOver = true }
            })
        }

        /// True once it is so; false when the time ran out first.
        func waits(for fact: KeyPath<Watch, Bool>, within seconds: TimeInterval) async -> Bool {
            let until = Date().addingTimeInterval(seconds)
            while !self[keyPath: fact] {
                guard Date() < until else { return false }
                try? await Task.sleep(for: .milliseconds(20))
            }
            return true
        }

        func end() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
        }
    }
}
