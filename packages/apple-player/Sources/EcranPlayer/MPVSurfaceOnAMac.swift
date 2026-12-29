#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import Domain

/// What mpv draws into on a Mac: a bare Metal layer, in a view of a view
/// controller the player's page hosts. The engine owns it; the page only
/// shows it.
///
/// **mpv draws at one size, the screen's, and the layer is scaled and
/// placed in the view** (`PictureFit`). A window on a Mac is any size and
/// changes it under a hand, and into full screen and out; the output
/// mpv draws a Metal layer by reads the layer's size once, when a
/// file's picture is set up, and is never told of another. A layer
/// sized with its view showed the picture at the size the window had
/// when the file began: small in a corner of a larger window, cut off
/// in a smaller one. So the size mpv draws at never changes, and what
/// it drew is fitted: the film fills a window of its own shape, and has
/// bars beside it where the view has another, as in full screen.
///
/// **The layer keeps its bounds, and is scaled by a transform.** What is
/// drawn into is as large as the layer's bounds say, whatever its
/// drawable's size was set to: a layer given the view's size would be
/// drawn into at that size, by an mpv that still draws at the first.
///
/// What that costs: in a small window mpv draws more than the window
/// shows. The size is that of the screen the app is on as the play
/// begins; on a larger screen later, the picture is scaled up until the
/// next play.
public final class MPVSurface: NSViewController {
    /// MoltenVK sometimes sets a 1×1 drawable to force-complete a present,
    /// which can stick (mpv-player/mpv#13651); those sizes are ignored.
    private final class Layer: CAMetalLayer {
        override var drawableSize: CGSize {
            get { super.drawableSize }
            set { if Int(newValue.width) > 1 && Int(newValue.height) > 1 { super.drawableSize = newValue } }
        }
    }

    /// The view the layer is in: it says when its size changed.
    private final class Canvas: NSView {
        var changed: () -> Void = {}

        override func setFrameSize(_ size: NSSize) {
            super.setFrameSize(size)
            changed()
        }
    }

    let metalLayer: CAMetalLayer = Layer()

    /// The film's shape, its width over its height as it is shown; nil
    /// until its first picture says. The engine's to set.
    var film: Double? {
        didSet { if film != oldValue { fit() } }
    }

    init() {
        super.init(nibName: nil, bundle: nil)
        // The size mpv draws at, for the whole play: the screen's, in its own pixels.
        let screen = NSScreen.main
        let points = screen?.frame.size ?? CGSize(width: 1920, height: 1080)
        let scale = screen?.backingScaleFactor ?? 2
        metalLayer.bounds = CGRect(origin: .zero, size: points)
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = CGSize(width: points.width * scale, height: points.height * scale)
        metalLayer.framebufferOnly = true
        metalLayer.backgroundColor = NSColor.black.cgColor
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    override public func loadView() {
        let view = Canvas(frame: metalLayer.bounds)
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.cgColor
        // What of the layer lies beyond the view is the bars beside the film.
        view.layer?.masksToBounds = true
        view.layer?.addSublayer(metalLayer)
        self.view = view
        view.changed = { [weak self] in self?.fit() }
    }

    override public func viewDidLayout() {
        super.viewDidLayout()
        fit()
    }

    /// The layer where the film fits the view, and at once: a frame that
    /// glided there would be a picture of the wrong size meanwhile.
    private func fit() {
        guard isViewLoaded else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let drawn = metalLayer.bounds.size
        let frame = PictureFit.frame(drawn: drawn, film: film, in: view.bounds.size)
        metalLayer.position = CGPoint(x: frame.midX, y: frame.midY)
        metalLayer.setAffineTransform(CGAffineTransform(scaleX: frame.width / drawn.width, y: frame.height / drawn.height))
        CATransaction.commit()
    }
}
#endif
