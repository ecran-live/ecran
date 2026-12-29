import Domain
import Presentation
import SwiftUI

/// A profile's round picture: one of the app's own (`ProfileAvatars`
/// has their names) on the profile's colour, or the first letter of its
/// name where it has none, or one this build does not draw.
struct ProfilePicture: View {
    let name: String
    let colour: Int
    /// The picture's name; nil: the letter.
    let picture: String?
    var size: CGFloat = Layout.profile

    var body: some View {
        let tint = Brand.profile(colour)
        ZStack {
            Circle().fill(LinearGradient(colors: [tint, tint.opacity(0.65)], startPoint: .top, endPoint: .bottom))
            if let drawn = ProfileAvatars.drawing(of: picture) {
                Text(drawn)
                    .font(.system(size: size * 0.56))
            } else {
                Text(name.prefix(1).uppercased())
                    .font(.system(size: size * 0.44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }

    /// The picture as the tab of who is watching shows it: drawn once
    /// into an image the tab bar takes as it is, colours and all (a tab
    /// has an image, not a view).
    @MainActor
    static func tabImage(of profile: Profile) -> UIImage? {
        let key = "\(profile.name.prefix(1))|\(profile.colour)|\(profile.picture ?? "")"
        if let kept = tabImages[key] { return kept }
        let renderer = ImageRenderer(content: ProfilePicture(name: profile.name, colour: profile.colour,
                                                             picture: profile.picture, size: tabSize))
        renderer.scale = 2
        let image = renderer.uiImage?.withRenderingMode(.alwaysOriginal)
        tabImages[key] = image
        return image
    }

    /// As tall as the tab bar's own symbols.
    private static let tabSize: CGFloat = 40
    @MainActor private static var tabImages: [String: UIImage] = [:]
}
