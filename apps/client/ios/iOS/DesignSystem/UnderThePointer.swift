import SwiftUI

/// What a trackpad's or a mouse's pointer does to what it is over, on
/// an iPad that has one: a picture rises a little and is outlined, a
/// row lightens. **It shows nothing that a finger cannot reach**: what
/// rises or lightens takes a tap as it did, and a finger sees none of
/// it, since a finger is no pointer to iOS.
private struct RisesUnderThePointer: ViewModifier {
    let by: CGFloat
    /// Whether the view itself is outlined: not one whose picture alone is.
    let outlined: Bool
    @State private var hasThePointer = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if outlined {
                    RoundedRectangle(cornerRadius: Layout.corner).strokeBorder(.white.opacity(hasThePointer ? 0.9 : 0), lineWidth: 2)
                }
            }
            .scaleEffect(hasThePointer ? by : 1)
            .shadow(color: .black.opacity(hasThePointer && outlined ? 0.5 : 0), radius: 10, y: 5)
            .animation(.easeOut(duration: 0.12), value: hasThePointer)
            .onHover { hasThePointer = $0 }
    }
}

private struct LightensUnderThePointer: ViewModifier {
    let from: Double
    let to: Double
    @State private var hasThePointer = false

    func body(content: Content) -> some View {
        content
            .background(.white.opacity(hasThePointer ? to : from), in: RoundedRectangle(cornerRadius: Layout.corner))
            .onHover { hasThePointer = $0 }
    }
}

extension View {
    /// A poster or a card: larger under the pointer, and outlined.
    func risesUnderThePointer(by scale: CGFloat = 1.05, outlined: Bool = true) -> some View {
        modifier(RisesUnderThePointer(by: scale, outlined: outlined))
    }

    /// A row or a tile: its ground lighter under the pointer. `from`:
    /// how light it is without one.
    func lightensUnderThePointer(from: Double = 0, to: Double = 0.08) -> some View {
        modifier(LightensUnderThePointer(from: from, to: to))
    }
}
