import SwiftUI

/// A picture to choose: it grows and takes a white edge under the focus,
/// and says so the moment it does (the page previews what is focused).
struct CardButtonStyle: ButtonStyle {
    var corner: CGFloat = Layout.corner
    var onFocus: (() -> Void)?

    func makeBody(configuration: Configuration) -> some View {
        Card(configuration: configuration, corner: corner, onFocus: onFocus)
    }

    private struct Card: View {
        let configuration: Configuration
        let corner: CGFloat
        let onFocus: (() -> Void)?
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .clipShape(RoundedRectangle(cornerRadius: corner))
                .overlay {
                    RoundedRectangle(cornerRadius: corner)
                        .strokeBorder(.white, lineWidth: isFocused ? 5 : 0)
                }
                .scaleEffect(isFocused ? (configuration.isPressed ? 1.04 : 1.08) : 1)
                .shadow(color: .black.opacity(isFocused ? 0.6 : 0), radius: 24, y: 14)
                .animation(.easeOut(duration: 0.18), value: isFocused)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
                .onChange(of: isFocused) { _, focused in
                    if focused { onFocus?() }
                }
        }
    }
}

/// A button of a page's main row: bright and solid under the focus,
/// glass otherwise. `prominent` is the one the page is for (Play).
///
/// Where the page says so (`pillsStandClear`), the button draws
/// nothing and keeps its place and its turn at the focus: a view made
/// clear from outside could not take the focus at all.
struct PillButtonStyle: ButtonStyle {
    var prominent = false
    /// Told the moment the button takes the focus (a page that scrolls
    /// shows the part the button is in).
    var onFocus: (() -> Void)?

    func makeBody(configuration: Configuration) -> some View {
        Pill(configuration: configuration, prominent: prominent, onFocus: onFocus)
    }

    private struct Pill: View {
        let configuration: Configuration
        let prominent: Bool
        let onFocus: (() -> Void)?
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.pillsStandClear) private var standsClear

        var body: some View {
            configuration.label
                .font(.system(size: 30, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, prominent ? 44 : 32)
                .frame(height: 76)
                .foregroundStyle(isFocused ? Color.black : Color.white)
                .background(background, in: RoundedRectangle(cornerRadius: 14))
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(isFocused ? (configuration.isPressed ? 1.02 : 1.07) : 1)
                .shadow(color: .black.opacity(isFocused ? 0.5 : 0), radius: 18, y: 10)
                .animation(.easeOut(duration: 0.15), value: isFocused)
                .opacity(standsClear ? 0 : 1)
                .animation(.easeInOut(duration: 0.25), value: standsClear)
                .onChange(of: isFocused) { _, focused in
                    if focused { onFocus?() }
                }
        }

        private var background: Color {
            if isFocused { return .white }
            return prominent ? Brand.accent : .white.opacity(0.16)
        }
    }
}

/// A small capsule for one of a row of choices: bright under the focus,
/// marked when it is the current choice.
struct ChipButtonStyle: ButtonStyle {
    var isSelected = false
    /// Told the moment the chip takes the focus.
    var onFocus: (() -> Void)?

    func makeBody(configuration: Configuration) -> some View {
        Chip(configuration: configuration, isSelected: isSelected, onFocus: onFocus)
    }

    private struct Chip: View {
        let configuration: Configuration
        let isSelected: Bool
        let onFocus: (() -> Void)?
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .font(.system(size: 26, weight: isSelected ? .bold : .regular))
                .padding(.horizontal, 26)
                .padding(.vertical, 10)
                .foregroundStyle(isFocused ? Color.black : Color.white.opacity(isSelected ? 1 : 0.7))
                .background(isFocused ? Color.white : Color.white.opacity(isSelected ? 0.22 : 0), in: Capsule())
                .scaleEffect(isFocused ? 1.08 : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
                .onChange(of: isFocused) { _, focused in
                    if focused { onFocus?() }
                }
        }
    }
}

extension EnvironmentValues {
    /// The page's main buttons draw nothing for now, and keep their
    /// place and the focus's way to them (a title's page, while its
    /// top says another title's name).
    @Entry var pillsStandClear = false
}
