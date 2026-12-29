import Domain
import Presentation
import SwiftUI

/// The plays of whoever is watching, as the server keeps them: by day,
/// the newest first, each with how far it went, its hour and the device
/// it was on. A press on a row opens its title's page. **Every way to
/// forget is a button under the focus**: "Forget" at each row's end, a
/// press to the right of the row, takes that one play out of the
/// history on every device; "Forget all" at the page's top asks once
/// more and takes every one. Opened from its tile on the home page; Menu
/// goes back there.
struct HistoryPage: View {
    @Environment(\.phrases) private var phrases
    @Environment(\.openRoute) private var openRoute
    @State private var model: HistoryModel
    @State private var isConfirmingForgetAll = false

    init(model: HistoryModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Layout.gutter)
                .padding(.top, 60)
                .padding(.bottom, 24)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Brand.ground.ignoresSafeArea())
        .ignoresSafeArea()
        // When the page appears and at every return to it: a play begun
        // from a title's page is a new line.
        .task { await model.refresh() }
        .onAppear { Task { await model.refresh() } }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog(phrases.history.forgetAll, isPresented: $isConfirmingForgetAll, titleVisibility: .visible) {
            Button(phrases.history.forgetAll, role: .destructive) { Task { await model.forgetAll() } }
            Button(phrases.common.cancel, role: .cancel) {}
        } message: {
            Text(phrases.history.forgetAllQuestion)
        }
    }

    /// Whose it is, why what was asked last was not done, and the way to
    /// forget all of it: not there while there is nothing to forget, so
    /// that the focus has nowhere to go that does nothing.
    private var header: some View {
        HStack(alignment: .lastTextBaseline, spacing: 24) {
            Text(model.heading)
                .font(.system(size: 58, weight: .heavy))
                .accessibilityIdentifier("history.heading")
            if let problem = model.problem {
                Text(problem)
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(2)
                    .accessibilityIdentifier("history.problem")
            }
            Spacer(minLength: 20)
            if !model.isEmpty {
                Button(phrases.history.forgetAll) { isConfirmingForgetAll = true }
                    .buttonStyle(PillButtonStyle())
                    .accessibilityIdentifier("history.forgetall")
            }
        }
        .focusSection()
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .reading:
            StatusNote(kind: .waiting, headline: model.heading)
        case .failed(let sentence):
            StatusNote(kind: .message, headline: sentence) { Task { await model.refresh() } }
        case .read:
            if model.isEmpty {
                StatusNote(kind: .message, headline: phrases.history.nothingPlayedYet, detail: phrases.history.whatIsListed)
                    .accessibilityIdentifier("history.nothing")
            } else {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(model.days) { day in
                            Text(day.heading)
                                .font(.system(size: 31, weight: .bold))
                                .padding(.top, 18)
                                .accessibilityIdentifier("history.day")
                            ForEach(day.rows) { row in
                                HistoryRow(row: row, open: { openRoute(.title(row.title)) }, forget: { Task { await model.forget(row) } })
                            }
                        }
                        if model.hasMore {
                            Button(phrases.history.earlierPlays) { Task { await model.readMore() } }
                                .buttonStyle(PillButtonStyle())
                                .disabled(model.isReadingMore)
                                .padding(.top, 18)
                                .accessibilityIdentifier("history.more")
                        }
                    }
                    .padding(.horizontal, Layout.gutter)
                    .padding(.bottom, 80)
                }
                .scrollClipDisabled()
            }
        }
    }
}

/// One play: the title's name (and the episode's), how far it went, its
/// hour and its device, as a line that opens the title's page; and
/// beside it the button that forgets the play.
private struct HistoryRow: View {
    @Environment(\.phrases) private var phrases
    let row: HistoryModel.Row
    let open: () -> Void
    let forget: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Button(action: open) {
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.name)
                            .font(.system(size: 28, weight: .semibold))
                            .lineLimit(1)
                        if let episode = row.episode {
                            Text(episode)
                                .font(.system(size: 21))
                                .opacity(0.65)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 20)
                    Text(row.far)
                        .font(.system(size: 24, weight: .medium))
                        .lineLimit(1)
                    Text(row.hour)
                        .font(.system(size: 24, weight: .medium).monospacedDigit())
                        .opacity(0.65)
                        .frame(width: 110, alignment: .trailing)
                    Text(row.device)
                        .font(.system(size: 24))
                        .opacity(0.65)
                        .lineLimit(1)
                        .frame(width: 420, alignment: .leading)
                }
            }
            .buttonStyle(ChoiceRowStyle())
            .accessibilityIdentifier("history.row")
            .accessibilityLabel(row.spoken)
            Button(phrases.history.forget, action: forget)
                .buttonStyle(PillButtonStyle())
                .accessibilityIdentifier("history.forget")
                .accessibilityLabel(phrases.history.forgetPlay(of: row.name))
        }
        .focusSection()
    }
}
