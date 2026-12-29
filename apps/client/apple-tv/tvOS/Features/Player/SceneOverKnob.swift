import CoreGraphics
import Domain
import SwiftUI

/// The file's picture at the place the knob has run to, over the knob,
/// while an arrow is held: the scene is found by eye.
/// Where there is none (that part of the file is not on this Apple TV
/// yet) nothing is drawn, and the bar's clock alone says where the
/// knob is, as before.
struct SceneOverKnob: View {
    let scene: ScenePicture

    /// As wide as the picture is drawn: a fifth of the screen.
    static let width: CGFloat = 400
    /// Clear of the knob under it.
    static let gap: CGFloat = 26

    /// How high this picture is drawn: a film's wide picture is lower
    /// than an episode's.
    var height: CGFloat {
        Self.width * CGFloat(scene.height) / CGFloat(max(1, scene.width))
    }

    var body: some View {
        if let image = scene.image {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.medium)
                .frame(width: Self.width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.9), lineWidth: 3) }
                .shadow(color: .black.opacity(0.6), radius: 18, y: 8)
                .accessibilityIdentifier("player.scene")
        }
    }
}
