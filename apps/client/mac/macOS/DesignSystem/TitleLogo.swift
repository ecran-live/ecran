import Domain
import SwiftUI

/// A title's own logo where the catalogue has one, whole within its
/// frame; its name in large letters until the logo arrives, and where
/// there is none. Artwork too dark for the app's ground (a black logo)
/// is drawn in white, as a shape.
struct TitleLogo: View {
    let title: Title
    /// The most room the logo takes.
    private let most: CGSize
    @State private var image: CGImage?
    @State private var inWhite = false

    init(title: Title, most: CGSize = CGSize(width: 360, height: 96)) {
        self.title = title
        self.most = most
        let ready = ImageStore.shared.ready(title.logo)
        _image = State(initialValue: ready)
        if let ready, let url = title.logo {
            _inWhite = State(initialValue: LogoTones.shared.isTooDark(ready, at: url))
        }
    }

    var body: some View {
        Group {
            if let image {
                // The artwork is the title's name: it says so to whoever
                // cannot see it, as the letters in its place do.
                Image(image, scale: 1, label: Text(title.name))
                    .renderingMode(inWhite ? .template : .original)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .frame(maxWidth: most.width, maxHeight: most.height, alignment: .bottomLeading)
            } else {
                Text(title.name)
                    .font(.system(size: 40, weight: .heavy))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }
        }
        .shadow(color: .black.opacity(0.6), radius: 8, y: 3)
        .task(id: title.logo) {
            guard let logo = title.logo else {
                image = nil
                return
            }
            let found = await ImageStore.shared.image(at: logo)
            inWhite = found.map { LogoTones.shared.isTooDark($0, at: logo) } ?? false
            image = found
        }
    }
}
