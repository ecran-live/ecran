import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What the file can be heard and read in, to choose from, as a sheet
/// from the screen's foot over a play that goes on: the sound and the
/// subtitles, a list each, the one that is on with a tick; and, in a
/// file that has subtitles, how they are drawn: their size, and whether
/// a dark box stands behind them. A tap chooses; "Done" closes it.
///
/// The lists stand side by side where the sheet is wide enough for
/// them, as on a phone on its side, and one under another where it is
/// not.
struct TracksSheet: View {
    @Environment(\.phrases) private var phrases
    let menu: PlayerScreen.TrackMenu
    /// How the subtitles are drawn now.
    let look: SubtitleLook
    let model: PlayerModel

    /// Narrower than this, the lists stand one under another.
    private static let sideBySideFrom: CGFloat = 560

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(phrases.player.done) { model.closeTracks() }
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("player.tracks.done")
            }
            .padding(.horizontal, 20)
            GeometryReader { geometry in
                if geometry.size.width >= Self.sideBySideFrom {
                    HStack(alignment: .top, spacing: 22) {
                        ForEach(lists) { list in
                            ScrollView(.vertical) { column(list) }
                        }
                    }
                    .padding(.horizontal, 20)
                } else {
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 22) {
                            ForEach(lists) { column($0) }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .presentationBackground(.ultraThinMaterial)
        .presentationDragIndicator(.visible)
    }

    /// One list of the sheet: its heading, what to choose from, and
    /// what a choice does.
    private struct Choices: Identifiable {
        let id: String
        let heading: String
        let options: [PlayerScreen.TrackOption]
        var lineAfter: Int?
        let choose: (PlayerScreen.TrackOption) -> Void
    }

    private var lists: [Choices] {
        var lists = [Choices(id: "audio", heading: phrases.player.audio, options: menu.audio) { option in
            if let track = option.track { model.chooseAudio(track) }
        }]
        guard !menu.subtitles.isEmpty else { return lists }
        lists.append(Choices(id: "subtitles", heading: phrases.player.subtitles, options: menu.subtitles,
                             lineAfter: menu.subtitlesLineAfter) { model.chooseSubtitles($0.track) })
        lists.append(Choices(id: "look", heading: phrases.tracks.subtitleStyle, options: looks, lineAfter: sizes.count) { option in
            var changed = look
            if let size = sizes.first(where: { $0.offset + 1 == option.id })?.element {
                changed.size = size
            } else {
                changed.hasBackground.toggle()
            }
            model.drawSubtitles(changed)
        })
        return lists
    }

    private var sizes: [EnumeratedSequence<[SubtitleLook.Size]>.Element] {
        Array(SubtitleLook.Size.allCases.enumerated())
    }

    /// The sizes, then the background as a line that is on or off.
    private var looks: [PlayerScreen.TrackOption] {
        sizes.map { PlayerScreen.TrackOption(track: $0.offset + 1, label: phrases.tracks.size($0.element), detail: nil,
                                             isOn: $0.element == look.size) }
            + [PlayerScreen.TrackOption(track: sizes.count + 1, label: phrases.tracks.background, detail: phrases.tracks.aDarkBoxBehindThem,
                                        isOn: look.hasBackground)]
    }

    private func column(_ list: Choices) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(list.heading)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.bottom, 4)
            ForEach(Array(list.options.enumerated()), id: \.element.id) { index, option in
                Button { list.choose(option) } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(option.label)
                                .font(.callout.weight(option.isOn ? .bold : .regular))
                            if let detail = option.detail {
                                Text(detail).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.heavy))
                            .foregroundStyle(Brand.accent)
                            .opacity(option.isOn ? 1 : 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("player.tracks.\(list.id)")
                .accessibilityAddTraits(option.isOn ? .isSelected : [])
                // Under the languages the household reads, a heavier line.
                Divider().opacity(index == (list.lineAfter ?? -1) - 1 && index < list.options.count - 1 ? 1 : 0.35)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
