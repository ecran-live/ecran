import Domain
import SwiftUI

/// A title's name as its own artwork, where the catalogue has it; as
/// large type until it arrives and where it has none. Artwork too dark
/// for the app's ground (a black logo) is drawn in white, as a shape.
struct TitleLogo: View {
    let title: Title
    var maxSize = CGSize(width: 620, height: 190)
    @State private var image: UIImage?
    @State private var inWhite = false

    init(title: Title, maxSize: CGSize = CGSize(width: 620, height: 190)) {
        self.title = title
        self.maxSize = maxSize
        let ready = ImageStore.shared.ready(title.logo)
        _image = State(initialValue: ready)
        if let ready, let url = title.logo {
            _inWhite = State(initialValue: LogoTones.shared.isTooDark(ready, at: url))
        }
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .renderingMode(inWhite ? .template : .original)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .frame(maxWidth: maxSize.width, maxHeight: maxSize.height, alignment: .bottomLeading)
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
                    .accessibilityLabel(title.name)
            } else {
                Text(title.name)
                    .font(.system(size: 76, weight: .heavy))
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .shadow(color: .black.opacity(0.6), radius: 12, y: 4)
                    .frame(maxWidth: maxSize.width + 240, alignment: .leading)
            }
        }
        .task(id: title.logo) {
            guard let url = title.logo else {
                image = nil
                return
            }
            var found = ImageStore.shared.ready(url)
            if found == nil { found = await ImageStore.shared.image(at: url) }
            inWhite = found.map { LogoTones.shared.isTooDark($0, at: url) } ?? false
            image = found
        }
    }
}
