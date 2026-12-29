import Presentation
import SwiftUI
import UIKit

/// Hears left or right of the remote held down, and let go. SwiftUI
/// says only that an arrow was pressed (`onMoveCommand`, once, however
/// long it stays down); the press itself, with its release, is UIKit's.
///
/// It listens at the window while its page is on the screen, beside
/// whatever has the focus and without taking a press from it: the
/// arrow's own press still does what it did. What a hold means is the
/// model's.
struct ArrowHolds: UIViewRepresentable {
    /// An arrow down this long is held.
    let after: TimeInterval
    let began: (PlayerScreen.Move) -> Void
    let ended: () -> Void

    func makeCoordinator() -> Listener { Listener() }

    func makeUIView(context: Context) -> Anchor {
        let anchor = Anchor()
        anchor.isUserInteractionEnabled = false
        anchor.listener = context.coordinator
        update(context.coordinator)
        return anchor
    }

    func updateUIView(_ anchor: Anchor, context: Context) {
        update(context.coordinator)
    }

    static func dismantleUIView(_ anchor: Anchor, coordinator: Listener) {
        coordinator.listen(at: nil)
    }

    private func update(_ listener: Listener) {
        listener.after = after
        listener.began = began
        listener.ended = ended
    }

    /// A view of no size: it is here to learn which window the page is in.
    final class Anchor: UIView {
        weak var listener: Listener?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            listener?.listen(at: window)
        }
    }

    @MainActor
    final class Listener: NSObject, UIGestureRecognizerDelegate {
        var after: TimeInterval = 0.5
        var began: (PlayerScreen.Move) -> Void = { _ in }
        var ended: () -> Void = {}
        private var recognizers: [UILongPressGestureRecognizer: PlayerScreen.Move] = [:]

        func listen(at window: UIWindow?) {
            for recognizer in recognizers.keys { recognizer.view?.removeGestureRecognizer(recognizer) }
            recognizers = [:]
            guard let window else { return }
            for (press, move) in [(UIPress.PressType.leftArrow, PlayerScreen.Move.left), (.rightArrow, .right)] {
                let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(changed(_:)))
                recognizer.allowedPressTypes = [NSNumber(value: press.rawValue)]
                // A thumb resting on the remote's surface is not a hold.
                recognizer.allowedTouchTypes = []
                recognizer.minimumPressDuration = after
                // The press stays the focus's own.
                recognizer.cancelsTouchesInView = false
                recognizer.delegate = self
                window.addGestureRecognizer(recognizer)
                recognizers[recognizer] = move
            }
        }

        @objc private func changed(_ recognizer: UILongPressGestureRecognizer) {
            guard let move = recognizers[recognizer] else { return }
            switch recognizer.state {
            case .began: began(move)
            case .ended, .cancelled, .failed: ended()
            default: break
            }
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
