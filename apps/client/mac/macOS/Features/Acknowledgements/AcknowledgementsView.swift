import SwiftUI

/// What the app contains that others wrote, in a window of its own
/// (the app's menu, "Acknowledgements"): the pieces down the left, and
/// on the right the one that is chosen, with what it does here, its
/// licence and the licence's text, which can be selected and copied.
///
/// It reads nothing but the folder the app carries
/// (`AcknowledgedFiles`), and asks nobody.
struct AcknowledgementsView: View {
    private let pieces = AcknowledgedFiles.all
    @State private var chosen: Acknowledged.ID?

    var body: some View {
        HStack(spacing: 0) {
            List(pieces, selection: $chosen) { piece in
                VStack(alignment: .leading, spacing: 2) {
                    Text(piece.name)
                    if let licence = piece.licence {
                        Text(licence)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("acknowledgements.piece.\(piece.name)")
            }
            .frame(width: 260)
            .accessibilityIdentifier("acknowledgements.pieces")
            Divider()
            if let piece = pieces.first(where: { $0.id == chosen }) ?? pieces.first {
                PieceText(piece: piece)
                    // Another piece begins at its top.
                    .id(piece.id)
            } else {
                Spacer()
            }
        }
        .frame(minWidth: 720, minHeight: 420)
        .onAppear { chosen = chosen ?? pieces.first?.id }
    }
}

/// One piece: its name, what the files say of it, and its texts one
/// under another, in letters of one width, as a licence is written.
private struct PieceText: View {
    let piece: Acknowledged

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(piece.name)
                        .font(.title2.weight(.semibold))
                        .accessibilityIdentifier("acknowledgements.name")
                    ForEach([piece.does, piece.version, piece.licence, piece.source].compactMap(\.self), id: \.self) { line in
                        Text(line)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(Array(piece.texts.enumerated()), id: \.offset) { _, text in
                    Divider()
                    Text(text)
                        .font(.system(.caption, design: .monospaced))
                        .accessibilityIdentifier("acknowledgements.text")
                }
            }
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
    }
}
