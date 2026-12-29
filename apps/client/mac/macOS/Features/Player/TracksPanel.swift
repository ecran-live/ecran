import Domain
import Phrasebook
import Presentation
import SwiftUI

/// What the file can be heard and read in, to choose from: the
/// subtitles and the sound, a column each, the one that is on with a
/// tick; and, in a file that has subtitles, how they are drawn: their
/// size, and whether a dark box stands behind them. A click chooses;
/// the cross, or Esc, closes it.
struct TracksPanel: View {
    @Environment(\.phrases) private var phrases
    let menu: PlayerScreen.TrackMenu
    /// How the subtitles are drawn now.
    let look: SubtitleLook
    let model: PlayerModel

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            if !menu.subtitles.isEmpty {
                column(phrases.player.subtitles, menu.subtitles, lineAfter: menu.subtitlesLineAfter) { model.chooseSubtitles($0.track) }
            }
            column(phrases.player.audio, menu.audio, lineAfter: nil) { option in
                if let track = option.track { model.chooseAudio(track) }
            }
            if !menu.subtitles.isEmpty {
                column(phrases.tracks.subtitleStyle, looks, lineAfter: sizes.count) { option in
                    var changed = look
                    if let size = sizes.first(where: { $0.offset + 1 == option.id })?.element {
                        changed.size = size
                    } else {
                        changed.hasBackground.toggle()
                    }
                    model.drawSubtitles(changed)
                }
            }
            Button { model.closeTracks() } label: {
                Image(systemName: "xmark")
                    .font(.callout.weight(.semibold))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(phrases.player.goBack)
        }
        .padding(18)
        .background(.black.opacity(0.86), in: RoundedRectangle(cornerRadius: 12))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 26)
        .padding(.bottom, 128)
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

    private func column(_ heading: String, _ options: [PlayerScreen.TrackOption], lineAfter: Int?,
                        choose: @escaping (PlayerScreen.TrackOption) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heading)
                .font(.callout.weight(.bold))
                .padding(.leading, 8)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                        Button { choose(option) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.heavy))
                                    .opacity(option.isOn ? 1 : 0)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(option.label).font(.callout)
                                    if let detail = option.detail {
                                        Text(detail).font(.caption).foregroundStyle(.white.opacity(0.6))
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(option.isOn ? .isSelected : [])
                        // Under the languages the household reads, a line.
                        if let lineAfter, index == lineAfter - 1, index < options.count - 1 {
                            Divider().padding(.vertical, 3)
                        }
                    }
                }
            }
            .frame(maxHeight: 300)
        }
        .frame(width: 230, alignment: .leading)
    }
}
