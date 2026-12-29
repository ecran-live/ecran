#if os(iOS)
import Domain
import UIKit

/// What mpv draws into on an iPhone and an iPad: a bare Metal layer, in
/// a view controller the player's screen hosts. The engine owns it; the
/// screen only shows it.
///
/// **mpv draws at one size, the screen's on its side, and the layer is
/// scaled and placed in the view** (`PictureFit`), as on a Mac
/// (`MPVSurfaceOnAMac`). An iPhone is turned while a film plays, and an
/// iPad's window is any size; the output mpv draws a Metal layer by
/// reads the layer's size once, when a file's picture is set up, and is
/// never told of another. A layer sized with its view showed the
/// picture, after a turn, where it was and as large as it was before
/// it. So the size mpv draws at never changes, and what it drew is
/// fitted: the film fills a view of its own shape, and has bars beside
/// it where the view has another; or, where somebody asked for a screen
/// that is filled (`fills`), covers the view and loses its edges.
///
/// **The screen's size on its side**, since that is how a film is
/// watched: held upright, the film is as wide as the view and is shown
/// smaller than it was drawn.
///
/// **The layer keeps its bounds, and is scaled by a transform.** What is
/// drawn into is as large as the layer's bounds say, whatever its
/// drawable's size was set to: a layer given the view's size would be
/// drawn into at that size, by an mpv that still draws at the first.
public final class MPVSurface: UIViewController {
    /// MoltenVK sometimes sets a 1×1 drawable to force-complete a present,
    /// which can stick (mpv-player/mpv#13651); those sizes are ignored.
    private final class Layer: CAMetalLayer {
        override var drawableSize: CGSize {
            get { super.drawableSize }
            set { if Int(newValue.width) > 1 && Int(newValue.height) > 1 { super.drawableSize = newValue } }
        }
    }

    let metalLayer: CAMetalLayer = Layer()

    /// The film's shape, its width over its height as it is shown; nil
    /// until its first picture says. The engine's to set.
    var film: Double? {
        didSet { if film != oldValue { fit() } }
    }

    /// The film covers the view, and loses what of it does not fit;
    /// else it is fitted whole, with bars beside it. The page's to set:
    /// what mpv drew is placed anew, and mpv is told nothing.
    public var fills = false {
        didSet { if fills != oldValue { fit() } }
    }

    init() {
        super.init(nibName: nil, bundle: nil)
        // The size mpv draws at, for the whole play: the screen's own
        // pixels, the longer side across. It is set before a view
        // exists, should mpv open its output first.
        let screen = UIScreen.main
        let pixels = screen.nativeBounds.size
        let scale = screen.nativeScale
        let drawn = CGSize(width: max(pixels.width, pixels.height), height: min(pixels.width, pixels.height))
        metalLayer.bounds = CGRect(x: 0, y: 0, width: drawn.width / scale, height: drawn.height / scale)
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = drawn
        metalLayer.framebufferOnly = true
        metalLayer.backgroundColor = UIColor.black.cgColor
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        // What of the layer lies beyond the view is the bars beside the film.
        view.clipsToBounds = true
        view.layer.addSublayer(metalLayer)
        fit()
    }

    override public func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        fit()
    }

    /// The layer where the film fits the view, and at once: a frame that
    /// glided there would be a picture of the wrong size meanwhile.
    private func fit() {
        guard isViewLoaded else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let drawn = metalLayer.bounds.size
        let frame = PictureFit.frame(drawn: drawn, film: film, fills: fills, in: view.bounds.size)
        metalLayer.position = CGPoint(x: frame.midX, y: frame.midY)
        metalLayer.setAffineTransform(CGAffineTransform(scaleX: frame.width / drawn.width, y: frame.height / drawn.height))
        CATransaction.commit()
    }
}
#endif
