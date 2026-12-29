import AVFoundation
import Domain
import SwiftUI

/// A title's trailer, playing without sound in a browse page's large
/// picture, in the artwork's place and under its fades.
///
/// It stays clear until its first frame is there, so the artwork shows
/// for as long as the server takes to hand the file out (the first time
/// a trailer is asked for, the server fetches it: some seconds). Its
/// end, and anything that keeps it from playing (the server has none:
/// a 404), is said once to `ended`; the model then puts the artwork back.
///
/// The system's player, not the app's engine: a preview is one muted
/// H.264 file read over HTTP, and nothing of a play (the start gate,
/// the stall count, the bytes kept on the device) applies to it. It
/// never keeps the Apple TV awake.
struct TrailerPicture: UIViewRepresentable {
    let trailer: Trailer
    /// True: it played to its end. False: it could not be played.
    let ended: @MainActor (Trailer, Bool) -> Void

    func makeUIView(context: Context) -> TrailerSurface {
        TrailerSurface(trailer: trailer, ended: ended)
    }

    func updateUIView(_ view: TrailerSurface, context: Context) {}

    static func dismantleUIView(_ view: TrailerSurface, coordinator: ()) {
        view.stop()
    }
}

final class TrailerSurface: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private let trailer: Trailer
    private let ended: @MainActor (Trailer, Bool) -> Void
    private let player = AVPlayer()
    private var watching: [NSKeyValueObservation] = []
    private var hearing: [any NSObjectProtocol] = []
    private var said = false

    init(trailer: Trailer, ended: @escaping @MainActor (Trailer, Bool) -> Void) {
        self.trailer = trailer
        self.ended = ended
        super.init(frame: .zero)
        alpha = 0
        isUserInteractionEnabled = false
        // For the remote's test: a trailer is in the large picture.
        isAccessibilityElement = true
        accessibilityIdentifier = "browse.trailer"
        accessibilityLabel = "Trailer"
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.allowsExternalPlayback = false
        guard let surface = layer as? AVPlayerLayer else { return }
        surface.videoGravity = .resizeAspectFill
        surface.player = player

        // A trailer's file may hold subtitles: they are for the page
        // behind a title's "Trailer" button, which plays it with its
        // sound. Here, under a page's rows, none is ever drawn.
        player.appliesMediaSelectionCriteriaAutomatically = false
        let asset = AVURLAsset(url: trailer.file)
        let item = AVPlayerItem(asset: asset)
        Task { [weak item] in
            guard let group = try? await asset.loadMediaSelectionGroup(for: .legible) else { return }
            item?.select(nil, in: group)
        }
        watching.append(surface.observe(\.isReadyForDisplay, options: [.new]) { [weak self] surface, _ in
            guard surface.isReadyForDisplay else { return }
            Task { @MainActor in
                UIView.animate(withDuration: 0.6) { self?.alpha = 1 }
            }
        })
        watching.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.finish(played: false) }
        })
        let centre = NotificationCenter.default
        hearing.append(centre.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.finish(played: true) }
        })
        hearing.append(centre.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.finish(played: false) }
        })
        player.replaceCurrentItem(with: item)
        player.play()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not made from a nib")
    }

    /// The view is going away: nothing is said of a trailer cut short.
    func stop() {
        said = true
        release()
    }

    private func finish(played: Bool) {
        guard !said else { return }
        said = true
        release()
        ended(trailer, played)
    }

    private func release() {
        watching.forEach { $0.invalidate() }
        watching = []
        hearing.forEach(NotificationCenter.default.removeObserver)
        hearing = []
        player.pause()
        player.replaceCurrentItem(with: nil)
    }
}
