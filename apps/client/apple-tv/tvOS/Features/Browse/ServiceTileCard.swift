import Presentation
import SwiftUI

/// One streaming service's tile: its wordmark on a light ground, as
/// the services draw their marks for a white page (most are dark or in
/// the service's own colour, and would vanish on the app's dark one).
/// Its name in type until the wordmark arrives and where the server
/// handed none on. A wordmark drawn in white is drawn in black here,
/// as a shape.
struct ServiceTileCard: View {
    let tile: ServiceTile
    var size = Layout.service
    @State private var image: UIImage?
    @State private var inBlack = false

    /// The tile's ground, and what is set on it.
    private static let ground = Color(white: 0.93)
    private static let ink = Color(white: 0.08)

    init(tile: ServiceTile, size: CGSize = Layout.service) {
        self.tile = tile
        self.size = size
        let ready = ImageStore.shared.ready(tile.logo)
        _image = State(initialValue: ready)
        if let ready, let url = tile.logo {
            _inBlack = State(initialValue: LogoTones.shared.isTooLight(ready, at: url))
        }
    }

    var body: some View {
        ZStack {
            Self.ground
            if let image {
                Image(uiImage: image)
                    .renderingMode(inBlack ? .template : .original)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Self.ink)
                    // A wordmark is wide and low, a badge nearly square:
                    // either stands inside the same room.
                    .frame(maxWidth: size.width * 0.66, maxHeight: size.height * 0.5)
            } else {
                Text(tile.name)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(Self.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 18)
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: tile.logo) {
            guard let url = tile.logo else {
                image = nil
                return
            }
            var found = ImageStore.shared.ready(url)
            if found == nil { found = await ImageStore.shared.image(at: url) }
            inBlack = found.map { LogoTones.shared.isTooLight($0, at: url) } ?? false
            image = found
        }
    }
}
