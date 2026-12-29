import Domain
import Presentation
import SwiftUI

/// The subtitles of whoever is watching, chosen away from a play. On the
/// left which language is on by itself: the household's two, or none.
/// Beside it how they look: three sizes and a dark box behind the
/// words, the same look the player's panel changes, over a sample drawn
/// where and about how the player draws them.
struct SubtitleStylePage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: SubtitleStyleModel

    private enum Field: Hashable {
        case language(SubtitleLanguage)
        case size(SubtitleLook.Size)
        case background
    }

    @FocusState private var focus: Field?

    init(model: SubtitleStyleModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ZStack {
            // Something to read them against: dark at the top, bright
            // where the subtitles are, which is where a box earns its keep.
            LinearGradient(stops: [.init(color: Brand.ground, location: 0), .init(color: Brand.accentDeep.opacity(0.55), location: 0.55),
                                   .init(color: Color(red: 0.78, green: 0.76, blue: 0.86), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            SubtitleSample(look: model.look, lines: phrases.settings.sampleLines)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            choices
                .padding(.top, 70)
                .padding(.leading, Layout.gutter)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .defaultFocus($focus, .language(model.reads))
        .onAppear {
            model.refresh()
            focus = .language(model.reads)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(phrases.settings.subtitles)
                .font(.system(size: 58, weight: .heavy))
                .accessibilityIdentifier("subtitles.heading")
            Text(model.viewer.map(phrases.settings.inEverythingThatPlays(for:)) ?? phrases.settings.inEverythingThatPlays)
                .font(.system(size: 25))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.bottom, 18)
            // Left for what is read, right for how it is drawn.
            HStack(alignment: .top, spacing: 60) {
                languages
                looks
            }
        }
    }

    private var languages: some View {
        VStack(alignment: .leading, spacing: 10) {
            columnHeading(phrases.settings.subtitleLanguage)
            ForEach(model.languages, id: \.self) { language in
                Button { model.read(language) } label: {
                    ChoiceRow(label: model.name(of: language), isOn: model.reads == language)
                }
                .buttonStyle(ChoiceRowStyle())
                .focused($focus, equals: .language(language))
                .accessibilityLabel(chosen(phrases.settings.subtitleLanguage(model.name(of: language)), model.reads == language))
            }
            Text(phrases.settings.onByItselfUnlessChosen)
                .font(.system(size: 21))
                .foregroundStyle(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
        .frame(width: 520, alignment: .leading)
        .focusSection()
    }

    private var looks: some View {
        VStack(alignment: .leading, spacing: 10) {
            columnHeading(phrases.settings.sizeAndBackground)
            ForEach(model.sizes, id: \.self) { size in
                Button { model.choose(size) } label: {
                    ChoiceRow(label: phrases.tracks.size(size), isOn: model.look.size == size)
                }
                .buttonStyle(ChoiceRowStyle())
                .focused($focus, equals: .size(size))
                .accessibilityLabel(chosen(phrases.tracks.sizeLabel(phrases.tracks.size(size)), model.look.size == size))
            }
            Button { model.setBackground(!model.look.hasBackground) } label: {
                ChoiceRow(label: phrases.tracks.background, detail: phrases.tracks.aDarkBoxBehindThem, isOn: model.look.hasBackground)
            }
            .buttonStyle(ChoiceRowStyle())
            .focused($focus, equals: .background)
            .padding(.top, 14)
            .accessibilityLabel(chosen(phrases.tracks.background, model.look.hasBackground))
            Text(phrases.settings.samePanelWhilePlaying)
                .font(.system(size: 21))
                .foregroundStyle(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
        .frame(width: 520, alignment: .leading)
        .focusSection()
    }

    private func columnHeading(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 23, weight: .semibold))
            .foregroundStyle(.white.opacity(0.75))
            .padding(.bottom, 4)
    }

    /// What is read aloud of a choice: its words, and that it is on.
    private func chosen(_ label: String, _ isOn: Bool) -> String {
        isOn ? phrases.common.chosen(label) : label
    }
}

/// Lines of subtitles as the player draws them: bold and white with a
/// dark edge, as tall as the renderer makes that size, the same way up
/// from the bottom of the screen.
private struct SubtitleSample: View {
    @Environment(\.phrases) private var phrases
    let look: SubtitleLook
    let lines: [String]

    /// The renderer's units are of a picture 720 high.
    private static let scale = 1080.0 / 720.0
    /// A line of the system's type is this much taller than its size.
    private static let lineOverSize = 1.19

    var body: some View {
        let line = Double(look.size.lineHeight) * Self.scale
        VStack(spacing: 0) {
            ForEach(lines, id: \.self) { text in
                Edged(text: text, size: line / Self.lineOverSize, edge: look.hasBackground ? 0 : 3.6)
                    .padding(.horizontal, look.hasBackground ? 12 : 0)
                    // Not into the screen's edge, which a plain background fills.
                    .background(.black.opacity(look.hasBackground ? 0.72 : 0), ignoresSafeAreaEdges: [])
            }
        }
        .padding(.bottom, 40 * Self.scale)
        .animation(.easeOut(duration: 0.2), value: look)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(phrases.tracks.sample(look.size, hasBackground: look.hasBackground))
        .accessibilityIdentifier("subtitles.sample")
    }

    /// White words with a dark edge all round, and a soft shadow.
    private struct Edged: View {
        let text: String
        let size: Double
        let edge: Double

        private static let around: [(x: Double, y: Double)] = [(1, 0), (-1, 0), (0, 1), (0, -1), (0.7, 0.7), (-0.7, 0.7), (0.7, -0.7), (-0.7, -0.7)]

        var body: some View {
            ZStack {
                if edge > 0 {
                    ForEach(0..<Self.around.count, id: \.self) { index in
                        words.foregroundStyle(.black)
                            .offset(x: Self.around[index].x * edge, y: Self.around[index].y * edge)
                    }
                }
                words.foregroundStyle(.white)
            }
            .shadow(color: .black.opacity(edge > 0 ? 0.6 : 0), radius: 2, x: 1.8, y: 1.8)
        }

        private var words: some View {
            Text(text)
                .font(.system(size: size, weight: .bold))
                .lineLimit(1)
        }
    }
}
