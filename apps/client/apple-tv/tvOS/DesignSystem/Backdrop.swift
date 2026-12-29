import SwiftUI

/// A title's wide picture across the whole screen, fading into the
/// ground on the left (where the words are) and at the bottom (where the
/// rows are). One picture cross-fades into the next.
///
/// `moving`: what plays in the picture's place, in its frame and under
/// its fades (a browse page's trailer); nothing by default.
struct Backdrop<Moving: View>: View {
    let url: URL?
    /// How far down the picture stays clear before it fades out, 0 to 1.
    var clearUntil = 0.3
    @ViewBuilder var moving: () -> Moving

    var body: some View {
        Brand.ground
            .overlay(alignment: .topTrailing) {
                RemoteImage(url: url, symbol: nil)
                    .id(url)
                    .transition(.opacity)
                    .frame(width: 1500, height: 844)
                    .overlay { moving() }
                    .mask {
                        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.45)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                    .mask {
                        LinearGradient(stops: [.init(color: .black, location: clearUntil), .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }
            .animation(.easeInOut(duration: 0.45), value: url)
            .ignoresSafeArea()
    }
}

extension Backdrop where Moving == EmptyView {
    init(url: URL?, clearUntil: Double = 0.3) {
        self.init(url: url, clearUntil: clearUntil) { EmptyView() }
    }
}
