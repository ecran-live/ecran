import Domain
import SwiftUI

/// The file's picture at a place on the line, with its time under it:
/// over the pointer while it points at the line, over the knob while it
/// holds it. A scene is found by eye. Where there is no picture to be
/// had (that part of the file is not on this Mac yet), the time alone.
struct SceneOverLine: View {
    let scene: ScenePicture?
    /// "16:22"
    let time: String

    /// As wide as the picture is drawn.
    static let width: CGFloat = 192
    /// The room its time takes, under the picture or alone.
    static let timeHigh: CGFloat = 22

    /// How high it stands for that scene: a film's wide picture is
    /// lower than an episode's; with none, its time alone.
    static func height(of scene: ScenePicture?) -> CGFloat {
        guard let scene, scene.image != nil else { return timeHigh }
        return width * CGFloat(scene.height) / CGFloat(max(1, scene.width)) + 5 + timeHigh
    }

    var body: some View {
        VStack(spacing: 5) {
            if let scene, let image = scene.image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.medium)
                    .frame(width: Self.width, height: Self.width * CGFloat(scene.height) / CGFloat(max(1, scene.width)))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.white.opacity(0.85), lineWidth: 1.5) }
                    .shadow(color: .black.opacity(0.6), radius: 8, y: 3)
            }
            Text(time)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(.black.opacity(0.75), in: Capsule())
        }
        // The place it is of, for whoever cannot see it; with a picture or
        // without is in its name, which is all macOS hands on of it.
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(scene?.image == nil ? "player.scene.time" : "player.scene")
        .accessibilityLabel(time)
        .allowsHitTesting(false)
    }
}
