import SwiftUI

/// One line of a list to choose from: a tick when it is the choice, its
/// words, and small print under them where there is any.
struct ChoiceRow: View {
    let label: String
    var detail: String?
    let isOn: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "checkmark")
                .font(.system(size: 22, weight: .bold))
                .opacity(isOn ? 1 : 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 28, weight: isOn ? .bold : .medium))
                    .lineLimit(1)
                if let detail {
                    Text(detail)
                        .font(.system(size: 19))
                        .opacity(0.6)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// A line of a list to choose from: bright and solid under the focus.
struct ChoiceRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .padding(.horizontal, 20)
                .frame(minHeight: 62)
                .foregroundStyle(isFocused ? Color.black : Color.white)
                .background(isFocused ? Color.white : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                .scaleEffect(isFocused ? (configuration.isPressed ? 1.0 : 1.03) : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}
