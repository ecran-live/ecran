#if os(tvOS)
import UIKit

/// What mpv draws into on an Apple TV: a bare Metal layer, in a view
/// controller the player's screen hosts. The engine owns it; the screen
/// only shows it. The screen there is one size for as long as a film
/// plays, and the layer has it.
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

    init() {
        super.init(nibName: nil, bundle: nil)
        // tvOS lays every app out on 1920 × 1080 points: the layer has a
        // size before the view exists, should mpv open its output first.
        metalLayer.frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        metalLayer.framebufferOnly = true
        metalLayer.backgroundColor = UIColor.black.cgColor
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("not used") }

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        metalLayer.frame = view.bounds
        metalLayer.contentsScale = traitCollection.displayScale
        view.layer.addSublayer(metalLayer)
    }

    override public func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        metalLayer.frame = view.bounds
    }
}
#endif
