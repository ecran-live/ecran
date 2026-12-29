import Domain
import Presentation
import SwiftUI

/// What a title is, at the top of a title's page: its name as artwork,
/// the line under it, what it is about. It draws the page's own title
/// or, while a card of one of the page's rows has the focus, that
/// card's title (`TitleFace`): one gives way to the other
/// where it stands, as a browse page's large preview does.
struct TitleHeader: View {
    @Environment(\.phrases) private var phrases
    let face: TitleFace

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            TitleLogo(title: face.title, maxSize: CGSize(width: 640, height: 200))
                // Another title, or the same one once its artwork is known.
                .id("\(face.title.id) \(face.title.logo?.absoluteString ?? "")")
                // For a test to read whose page top this is.
                .accessibilityIdentifier("title.name")
            MetaLine(title: face.title, runtime: face.runtime)
            if face.notHere {
                Label(phrases.browse.notHereYet, systemImage: "clock")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
            if let overview = face.overview {
                Text(overview)
                    .font(.system(size: 27))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(3)
                    .frame(maxWidth: 860, alignment: .leading)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: face)
    }
}
