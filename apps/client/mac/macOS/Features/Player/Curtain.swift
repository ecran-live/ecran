import Domain
import Phrasebook
import SwiftUI

/// Before the picture, and in its place when there will be none: the
/// title's artwork, its name, and one sentence of what the app is doing
/// about it or why it cannot. One page from the click to the picture.
struct Curtain<Below: View>: View {
    let title: Title?
    let heading: String
    var episodeLine: String?
    /// The sentence the page owes.
    var status: String?
    /// Under it, in smaller letters.
    var patience: String?
    /// How far the start has got, 0 to 1: a thin line along the foot.
    var progress: Double?
    /// The page waits, and says so with a turning mark.
    var waits = true
    @ViewBuilder var below: () -> Below

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.black
            RemoteImage(url: title?.backdrop, symbol: nil)
                .opacity(0.45)
                .accessibilityHidden(true)
            LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 8) {
                Text(title?.name ?? heading)
                    .font(.system(size: 34, weight: .heavy))
                    .lineLimit(2)
                if let episodeLine {
                    Text(episodeLine)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
                if let status {
                    HStack(spacing: 10) {
                        if waits { ProgressView().controlSize(.small) }
                        Text(status)
                            .font(.title3.weight(.semibold))
                            .accessibilityIdentifier("player.status")
                    }
                    .padding(.top, 10)
                }
                if let patience {
                    Text(patience)
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(maxWidth: 560, alignment: .leading)
                }
                below()
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 44)
            if let progress {
                GeometryReader { geometry in
                    Rectangle().fill(Brand.accent)
                        .frame(width: geometry.size.width * min(1, max(0, progress)), height: 3)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .animation(.easeOut(duration: 0.3), value: progress)
            }
        }
    }
}

extension Curtain where Below == EmptyView {
    init(title: Title?, heading: String, episodeLine: String? = nil, status: String? = nil, patience: String? = nil,
         progress: Double? = nil, waits: Bool = true) {
        self.init(title: title, heading: heading, episodeLine: episodeLine, status: status, patience: patience,
                  progress: progress, waits: waits) { EmptyView() }
    }
}
