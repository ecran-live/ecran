import SwiftUI

/// A picture from the catalogue, filling its frame; a quiet symbol until
/// it arrives, or when there is none; or a name and what stands under it,
/// for as long as no picture is there (the catalogue names some that are
/// not).
struct RemoteImage: View {
    let url: URL?
    var symbol: String? = "film"
    var name: (text: String, under: String?)?
    @State private var image: UIImage?
    @State private var failed = false

    init(url: URL?, symbol: String? = "film", name: (text: String, under: String?)? = nil) {
        self.name = name
        self.url = url
        self.symbol = symbol
        _image = State(initialValue: ImageStore.shared.ready(url))
    }

    var body: some View {
        Brand.placeholder
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill().transition(.opacity)
                } else if let name, !name.text.isEmpty {
                    VStack(spacing: 10) {
                        Text(name.text)
                            .font(.system(size: 27, weight: .bold))
                            .multilineTextAlignment(.center)
                            .lineLimit(5)
                            .minimumScaleFactor(0.7)
                        if let under = name.under {
                            Text(under).font(.system(size: 22, weight: .medium)).foregroundStyle(.secondary)
                        }
                    }
                    .padding(16)
                } else if let symbol, url == nil || failed {
                    Image(systemName: symbol)
                        .font(.title3)
                        .foregroundStyle(.tertiary)
                }
            }
            .clipped()
            .task(id: url) {
                failed = false
                guard let url else {
                    image = nil
                    return
                }
                if let ready = ImageStore.shared.ready(url) {
                    image = ready
                    return
                }
                image = nil
                let loaded = await ImageStore.shared.image(at: url)
                guard !Task.isCancelled else { return }
                withAnimation(.easeIn(duration: 0.2)) { image = loaded }
                failed = loaded == nil
            }
    }
}
