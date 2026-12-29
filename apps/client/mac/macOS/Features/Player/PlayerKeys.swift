import Presentation
import SwiftUI

/// A play's keys, beside Esc, which is the page's own way out.
///
/// - **Space** pauses and plays.
/// - **Left and right** go 10 s back and forward. Held down, the line's
///   knob runs that way, faster the longer it is held, and the picture
///   goes there when the key is let go: what an arrow of the Apple TV's
///   remote does, with the keyboard's own repeating as the sign that a
///   key is held.
/// - **Up and down** are the sound, a step a press, and a held key goes
///   on; **M** silences it and ends a silence.
/// - **F** takes the window to full screen and back.
/// - **S** goes past the intro or the recap, while one plays.
///
/// Each is an item of the menu bar too, with its key beside it
/// (`PlaybackMenu`): a key is never the only way. What a key means is
/// the model's.
struct PlayerKeys: ViewModifier {
    let model: PlayerModel
    /// An arrow is held, and the knob runs.
    @State private var runs = false

    func body(content: Content) -> some View {
        content
            .onKeyPress(.space) {
                model.togglePause()
                return .handled
            }
            .onKeyPress(keys: [.leftArrow, .rightArrow], phases: .all) { press in
                // With Command or Option an arrow is somebody else's (the menu's "Next Episode").
                guard press.modifiers.isDisjoint(with: [.command, .option, .control]) else { return .ignored }
                let direction: PlayerScreen.Move = press.key == .leftArrow ? .left : .right
                switch press.phase {
                case .down:
                    model.seek(by: direction == .right ? PlayerModel.step : -PlayerModel.step)
                case .repeat:
                    if !runs {
                        runs = true
                        model.hold(direction, onTheLine: true)
                    }
                case .up:
                    if runs {
                        runs = false
                        model.release()
                    }
                default:
                    break
                }
                return .handled
            }
            .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                guard press.modifiers.isDisjoint(with: [.command, .option, .control]) else { return .ignored }
                model.changeSound(by: press.key == .upArrow ? 1 : -1)
                return .handled
            }
            .onKeyPress(keys: ["m"]) { press in
                guard press.modifiers.isDisjoint(with: [.command, .option, .control]) else { return .ignored }
                model.toggleMute()
                return .handled
            }
            .onKeyPress(keys: ["f"]) { press in
                guard press.modifiers.isDisjoint(with: [.command, .option, .control]) else { return .ignored }
                TheWindow.toggleFullScreen(by: "F, \(press.phase == .repeat ? "said again by a held key" : "pressed")")
                return .handled
            }
            .onKeyPress(keys: ["s"]) { press in
                guard press.modifiers.isDisjoint(with: [.command, .option, .control]), model.screen.skip != nil else { return .ignored }
                model.skipIntro()
                return .handled
            }
            .onDisappear {
                if runs { model.release() }
            }
    }
}
