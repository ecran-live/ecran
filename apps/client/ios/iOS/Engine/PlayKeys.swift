import SwiftUI
import UIKit

/// What of a play's keys and its pointer SwiftUI has no word for on
/// these devices: an arrow that is held, Esc, and a pointer that goes
/// while the film plays with nothing over it.
///
/// **A held arrow.** A menu's command (`EcranCommands`) is told that a
/// key was pressed and never that it was let go, and a view's own keys
/// (`onKeyPress`) are not to be relied on with a keyboard on an iPad.
/// UIKit says a key down and a key up to whatever has the keys: a view
/// controller under the play's page, which asks for them while the
/// page has the screen to itself. Left and right go ten seconds at
/// once; held past `holdsAfter` the line's knob runs that way, and the
/// picture goes there when the key is let go. **Esc** is handed to the
/// page. Every other key, and every key with ⌘, ⌥ or ⌃, is handed on:
/// it is a menu's.
///
/// **The pointer.** While `hidesThePointer`, the window answers UIKit
/// that the pointer is hidden over it; when that changes, UIKit is
/// told to ask again.
struct PlayKeys: UIViewControllerRepresentable {
    enum Arrow { case left, right }

    /// Whether the page has the screen to itself: not under a sheet,
    /// whose own the keys then are.
    let hasTheKeys: Bool
    let hidesThePointer: Bool
    let pressed: (Arrow) -> Void
    let held: (Arrow) -> Void
    let letGo: () -> Void
    let escaped: () -> Void

    /// How long an arrow is down before it counts as held.
    static let holdsAfter: TimeInterval = 0.4

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.keys = self
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        let before = controller.keys
        controller.keys = self
        if hasTheKeys, before?.hasTheKeys == false { controller.takeTheKeys() }
        if !hasTheKeys { controller.letGoOfEverything() }
        if before?.hidesThePointer != hidesThePointer { controller.pointer?.invalidate() }
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.letGoOfEverything()
        controller.leaveTheWindow()
    }

    final class Controller: UIViewController, UIPointerInteractionDelegate {
        var keys: PlayKeys?
        private(set) var pointer: UIPointerInteraction?
        private weak var pointed: UIView?
        /// The arrow that is down, and what waits to call it held.
        private var down: (code: UIKeyboardHIDUsage, arrow: Arrow)?
        private var waits: Timer?
        private var runs = false

        override var canBecomeFirstResponder: Bool { true }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            takeTheKeys()
            // Over the whole window: the page's own views are over this one.
            if pointer == nil, let window = view.window {
                let interaction = UIPointerInteraction(delegate: self)
                window.addInteraction(interaction)
                pointer = interaction
                pointed = window
            }
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            letGoOfEverything()
            leaveTheWindow()
        }

        func takeTheKeys() {
            if keys?.hasTheKeys == true, view.window != nil, !isFirstResponder { becomeFirstResponder() }
        }

        func leaveTheWindow() {
            if let pointer { pointed?.removeInteraction(pointer) }
            pointer = nil
        }

        /// A key that is down when the page loses the keys is let go.
        func letGoOfEverything() {
            waits?.invalidate()
            waits = nil
            down = nil
            if runs {
                runs = false
                keys?.letGo()
            }
        }

        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            var handedOn = Set<UIPress>()
            for press in presses {
                guard let keys, keys.hasTheKeys, let key = press.key,
                      key.modifierFlags.isDisjoint(with: [.command, .alternate, .control]) else {
                    handedOn.insert(press)
                    continue
                }
                switch key.keyCode {
                case .keyboardLeftArrow, .keyboardRightArrow:
                    let arrow: Arrow = key.keyCode == .keyboardLeftArrow ? .left : .right
                    letGoOfEverything()
                    down = (key.keyCode, arrow)
                    keys.pressed(arrow)
                    waits = Timer.scheduledTimer(withTimeInterval: PlayKeys.holdsAfter, repeats: false) { [weak self] _ in
                        MainActor.assumeIsolated {
                            guard let self, self.down?.code == key.keyCode else { return }
                            self.runs = true
                            self.keys?.held(arrow)
                        }
                    }
                case .keyboardEscape:
                    keys.escaped()
                default:
                    handedOn.insert(press)
                }
            }
            if !handedOn.isEmpty { super.pressesBegan(handedOn, with: event) }
        }

        override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            ended(presses)
            super.pressesEnded(presses, with: event)
        }

        override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            ended(presses)
            super.pressesCancelled(presses, with: event)
        }

        private func ended(_ presses: Set<UIPress>) {
            if let down, presses.contains(where: { $0.key?.keyCode == down.code }) { letGoOfEverything() }
        }

        func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
            keys?.hidesThePointer == true ? .hidden() : nil
        }
    }
}
