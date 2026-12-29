import Domain
import Phrasebook
import SwiftUI

/// Before the picture, and in its place when there will be none: the
/// title's artwork, its name, and one sentence of what the app is doing
/// about it or why it cannot. One page from the tap to the picture.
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
            if let progress {
                GeometryReader { geometry in
                    Rectangle().fill(Brand.accent)
                        .frame(width: geometry.size.width * min(1, max(0, progress)), height: 3)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .animation(.easeOut(duration: 0.3), value: progress)
            }
        }
        .ignoresSafeArea()
        // The words keep clear of the screen's corners and of what is
        // cut out of it; the picture behind them does not.
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title?.name ?? heading)
                    .font(.title.weight(.heavy))
                    .lineLimit(2)
                if let episodeLine {
                    Text(episodeLine)
                        .font(.headline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
                if let status {
                    HStack(spacing: 10) {
                        if waits { ProgressView().controlSize(.small).tint(.white) }
                        Text(status)
                            .font(.headline)
                            .accessibilityIdentifier("player.status")
                    }
                    .padding(.top, 8)
                }
                if let patience {
                    Text(patience)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(maxWidth: 520, alignment: .leading)
                }
                below()
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 26)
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

/// A round button over the picture: the way out, and what the bar's
/// corners hold. As large as a finger needs, whatever is drawn in it.
struct RoundButton: View {
    let symbol: String
    /// Read aloud, and found by.
    let name: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .frame(width: size, height: size)
                .background(.white.opacity(0.16), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
