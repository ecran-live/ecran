import Presentation
import SwiftUI

/// The app's own keyboard: the digits, then the letters in a
/// typewriter's three rows, each centred under the one above as a
/// phone's are; delete at the end of the last row of letters, and under
/// them a space bar and "clear". Which keys there are and what a press
/// types is `SearchKeys`'; this draws them and says which was pressed.
struct QwertyKeyboard: View {
    @Environment(\.phrases) private var phrases
    let press: (SearchKey) -> Void

    private static let key = CGSize(width: 60, height: 66)
    private static let gap: CGFloat = 4
    /// Ten keys across.
    static let width = 10 * key.width + 9 * gap
    /// Four rows of letters and digits and the row under them.
    static let height = 5 * key.height + 4 * gap

    private let rows = SearchKeys.qwerty

    var body: some View {
        VStack(spacing: Self.gap) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: Self.gap) {
                    ForEach(rows[index], id: \.self) { key in
                        button(key, width: Self.key.width)
                    }
                }
                .frame(width: Self.width)
                // In the room the shortest row leaves at its right end.
                .overlay(alignment: .trailing) {
                    if index == rows.count - 1 { button(.delete, width: Self.wide(1.5)) }
                }
            }
            HStack(spacing: Self.gap) {
                button(.space, width: Self.wide(7))
                button(.clear, width: Self.wide(3))
            }
        }
        .frame(width: Self.width)
    }

    /// As wide as so many keys and the gaps between them.
    private static func wide(_ keys: CGFloat) -> CGFloat {
        keys * key.width + (keys - 1) * gap
    }

    private func button(_ key: SearchKey, width: CGFloat) -> some View {
        Button { press(key) } label: {
            Group {
                switch key {
                case .character(let character): Text(String(character))
                case .space: Text(phrases.search.space).font(.system(size: 26, weight: .semibold))
                case .clear: Text(phrases.search.clear).font(.system(size: 26, weight: .semibold))
                case .delete: Image(systemName: "delete.left.fill").font(.system(size: 30, weight: .semibold))
                }
            }
            .frame(width: width, height: Self.key.height)
        }
        .buttonStyle(KeyStyle())
        .accessibilityLabel(name(of: key))
    }

    /// What a key is called, for whoever cannot see it and for a test.
    private func name(of key: SearchKey) -> String {
        switch key {
        case .character(let character): String(character)
        case .space: phrases.search.space
        case .delete: phrases.search.delete
        case .clear: phrases.search.clear
        }
    }
}

/// A key: its letter on a faint ground, white with a dark letter under
/// the focus.
private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Key(configuration: configuration)
    }

    private struct Key: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .font(.system(size: 38, weight: .medium, design: .rounded))
                .foregroundStyle(isFocused ? Color.black : Color.white.opacity(0.85))
                .background(isFocused ? Color.white : Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                .scaleEffect(isFocused ? (configuration.isPressed ? 1.04 : 1.14) : 1)
                .shadow(color: .black.opacity(isFocused ? 0.5 : 0), radius: 10, y: 6)
                .zIndex(isFocused ? 1 : 0)
                .animation(.easeOut(duration: 0.12), value: isFocused)
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
        }
    }
}
