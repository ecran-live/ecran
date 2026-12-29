import SwiftUI

/// What a pane shows instead of its content: a wait, or a sentence with
/// a way to try again (the screen says what it is waiting on).
struct StatusNote: View {
    enum Kind {
        case waiting
        case message
    }

    let kind: Kind
    let headline: String
    var detail: String?
    var retry: (() -> Void)?
    @Environment(\.phrases) private var phrases

    var body: some View {
        VStack(spacing: 24) {
            if kind == .waiting { ProgressView() }
            Text(headline)
                .font(.headline)
                .multilineTextAlignment(.center)
            if let detail {
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let retry {
                Button(phrases.common.tryAgain, action: retry).buttonStyle(PillButtonStyle())
            }
        }
        .frame(maxWidth: 900)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 60)
    }
}
