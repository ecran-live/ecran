import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The plays of whoever is watching, as the server keeps them: by day,
/// the newest first, each with how far it went, its hour and the device
/// it was on, the words under one another. A tap on a row opens its
/// title's page; **the button at a row's end takes that one play out of
/// the history, on every device, and no swipe does**; "Forget all"
/// takes every one, once it was asked again. No device keeps a copy:
/// the server is asked whenever the page shows.
struct HistoryPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.layout) private var layout
    @Environment(\.isUnderAPlay) private var isUnderAPlay
    @Environment(\.openPage) private var openPage
    @State private var model: HistoryModel
    @State private var isConfirmingForgetAll = false

    init(model: HistoryModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 12) {
                header
                if let problem = model.problem {
                    Text(problem)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("history.problem")
                }
                content
            }
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, layout.gutter)
            .padding(.top, 14)
            .padding(.bottom, 30)
        }
        .background(Brand.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        // When the page appears and at every return to it: a play begun
        // from a title's page is a new line.
        .task { await model.refresh() }
        .onChange(of: isUnderAPlay) { _, under in
            if !under { Task { await model.refresh() } }
        }
        .confirmationDialog(phrases.history.forgetAll, isPresented: $isConfirmingForgetAll, titleVisibility: .visible) {
            Button(phrases.history.forgetAll, role: .destructive) { Task { await model.forgetAll() } }
                .accessibilityIdentifier("history.forgetall.confirm")
            Button(phrases.common.cancel, role: .cancel) {}
        } message: {
            Text(phrases.history.forgetAllQuestion)
        }
    }

    /// Whose it is, and the way to forget all of it: dimmed while there
    /// is nothing to forget.
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(model.heading)
                .font(.largeTitle.weight(.bold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("history.heading")
            Spacer(minLength: 0)
            Button(phrases.history.forgetAll) { isConfirmingForgetAll = true }
                .lineLimit(1)
                .fixedSize()
                .disabled(model.isEmpty)
                .accessibilityIdentifier("history.forgetall")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .reading:
            ProgressView()
                .controlSize(.small)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
        case .failed(let sentence):
            ProblemNote(headline: sentence) { Task { await model.refresh() } }
        case .read:
            if model.isEmpty {
                ProblemNote(headline: phrases.history.nothingPlayedYet, detail: phrases.history.whatIsListed)
                    .accessibilityIdentifier("history.nothing")
            } else {
                ForEach(model.days) { day in
                    Text(day.heading)
                        .font(.headline)
                        .padding(.top, 8)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("history.day")
                    VStack(spacing: 0) {
                        ForEach(day.rows) { row in
                            HistoryRow(row: row, open: { openPage(.title(row.title)) }, forget: { Task { await model.forget(row) } })
                            if row.id != day.rows.last?.id { Divider().opacity(0.4) }
                        }
                    }
                    .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: Layout.corner))
                }
                if model.hasMore {
                    Button(phrases.history.earlierPlays) { Task { await model.readMore() } }
                        .disabled(model.isReadingMore)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .accessibilityIdentifier("history.more")
                }
            }
        }
    }
}

/// One play: the title's poster, its name (and the episode's), then how
/// far it went, its hour and its device in one line that breaks where
/// it must, and the line of how far under them; at the row's end the
/// button that forgets it. The row itself opens the title's page.
private struct HistoryRow: View {
    @Environment(\.phrases) private var phrases
    let row: HistoryModel.Row
    let open: () -> Void
    let forget: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(alignment: .top, spacing: 12) {
                    RemoteImage(url: row.title.poster)
                        .frame(width: 34, height: 51)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.name)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        if let episode = row.episode {
                            Text(episode)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Text([row.far, row.hour, row.device].joined(separator: " · "))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        ProgressLine(fraction: row.fraction)
                            .frame(width: 120)
                            .padding(.top, 3)
                    }
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("history.row")
            .accessibilityLabel(row.spoken)
            Button(phrases.history.forget, action: forget)
                .font(.footnote.weight(.semibold))
                .buttonStyle(.bordered)
                .tint(.white)
                .fixedSize()
                .accessibilityIdentifier("history.forget")
                .accessibilityLabel(phrases.history.forgetPlay(of: row.name))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .lightensUnderThePointer(to: 0.05)
    }
}
