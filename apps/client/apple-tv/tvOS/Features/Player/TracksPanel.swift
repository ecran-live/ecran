import Domain
import Presentation
import SwiftUI

/// The subtitles and the sound of the file that plays, to choose from:
/// over the right of the picture, which plays on. The focus starts on
/// what is on now, in the column whose button opened the panel. The
/// subtitles of the languages the household reads come first, with a
/// line under them and every other language below. A choice closes the
/// panel (the picture is the answer); Menu goes back to the bar. How
/// the subtitles are drawn is the third column: small, medium, large,
/// and a dark box behind them.
struct TracksPanel: View {
    @Environment(\.phrases) private var phrases
    let menu: PlayerScreen.TrackMenu
    let look: SubtitleLook
    /// The column the focus starts in.
    var startsOn = MediaTrack.Kind.subtitles
    let chooseSubtitles: (Int?) -> Void
    let chooseAudio: (Int) -> Void
    let draw: (SubtitleLook) -> Void

    private enum Field: Hashable {
        case subtitles(Int)
        case audio(Int)
        case look(Int)
    }

    @FocusState private var focus: Field?

    var body: some View {
        HStack(alignment: .top, spacing: 40) {
            column(phrases.tracks.subtitles, empty: phrases.tracks.fileHasNoSubtitles, options: menu.subtitles, field: Field.subtitles,
                   lineAfter: menu.subtitlesLineAfter) {
                chooseSubtitles($0.track)
            }
            column(phrases.tracks.audio, empty: phrases.tracks.fileHasNoSound, options: menu.audio, field: Field.audio) { option in
                if let track = option.track { chooseAudio(track) }
            }
            if !menu.subtitles.isEmpty {
                column(phrases.tracks.subtitleStyle, empty: "", options: looks, field: Field.look, width: 330) { option in
                    var changed = look
                    if let size = sizes.first(where: { $0.offset + 1 == option.id })?.element {
                        changed.size = size
                    } else {
                        changed.hasBackground.toggle()
                    }
                    draw(changed)
                }
            }
        }
        .padding(.top, 70)
        .padding(.trailing, Layout.gutter - 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .background {
            LinearGradient(stops: [.init(color: .clear, location: menu.subtitles.isEmpty ? 0.3 : 0.12),
                                   .init(color: .black.opacity(0.9), location: menu.subtitles.isEmpty ? 0.62 : 0.42)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .ignoresSafeArea()
        .defaultFocus($focus, start)
        .onAppear { focus = start }
    }

    /// What is on in the column the panel was opened for: the subtitles
    /// (or "Off"), or the sound that plays; the sound too in a file
    /// without subtitles.
    private var start: Field? {
        let sound = (menu.audio.first(where: \.isOn) ?? menu.audio.first).map { Field.audio($0.id) }
        if startsOn == .audio, let sound { return sound }
        if let on = menu.subtitles.first(where: \.isOn) ?? menu.subtitles.first { return .subtitles(on.id) }
        return sound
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

    private func column(_ heading: String, empty: String, options: [PlayerScreen.TrackOption],
                        field: @escaping (Int) -> Field, width: CGFloat = 430, lineAfter: Int? = nil,
                        choose: @escaping (PlayerScreen.TrackOption) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(heading)
                .font(.system(size: 27, weight: .semibold))
                .foregroundStyle(Brand.accent)
                .padding(.leading, 16)
            if options.isEmpty {
                Text(empty)
                    .font(.system(size: 25))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.leading, 16)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                            // Over it, what the household reads; under it, the rest.
                            if index == lineAfter {
                                Capsule().fill(.white.opacity(0.3))
                                    .frame(height: 2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 10)
                            }
                            Button { choose(option) } label: { ChoiceRow(label: option.label, detail: option.detail, isOn: option.isOn) }
                                .buttonStyle(ChoiceRowStyle())
                                .focused($focus, equals: field(option.id))
                                .accessibilityLabel(option.isOn ? phrases.common.chosen("\(heading): \(option.label)") : "\(heading): \(option.label)")
                        }
                    }
                    // Room for the row under the focus to grow into.
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
        }
        .frame(width: width, alignment: .topLeading)
        .focusSection()
    }
}
