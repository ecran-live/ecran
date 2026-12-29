import Presentation
import SwiftUI

/// A profile's round picture: one of the app's own (`ProfileAvatars`
/// has their names and how each is drawn) on the profile's colour, or
/// the first letter of its name where it has none.
struct ProfilePicture: View {
    let name: String
    let colour: Int
    /// The picture's name; nil: the letter.
    let picture: String?
    var size: CGFloat = 24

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
        .accessibilityHidden(true)
    }
}
