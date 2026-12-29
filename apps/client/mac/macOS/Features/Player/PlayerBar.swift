import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The bar over the picture: on a pause, and for a few seconds after the
/// pointer moved. At the top, the way back and what is playing. At the
/// foot, the line of the file with what of it is already on this Mac,
/// where the play is and what is left, and a button for each thing the
/// player can do now. A click on the line goes there. At the buttons'
/// end, the sound: a button that silences it, and its level to drag.
struct PlayerBar: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen
    let model: PlayerModel
    let leave: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            head
            Spacer(minLength: 0)
            foot
        }
    }

    private var head: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: leave) {
                Image(systemName: "chevron.left")
                    .font(.title3.weight(.semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(phrases.player.goBack)
            .accessibilityLabel(phrases.player.goBack)
            VStack(alignment: .leading, spacing: 2) {
                Text(screen.title?.name ?? screen.heading)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                if let line = screen.episodeLine {
                    Text(line)
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if let tracks = screen.tracks {
                Text(tracks.summary)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        // Clear of the window's three buttons.
        .padding(.top, 34)
        .padding(.horizontal, 22)
        .padding(.bottom, 50)
        .background {
            LinearGradient(colors: [.black.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom)
        }
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 10) {
            if screen.phase == .paused {
                Label(phrases.player.paused, systemImage: "pause.fill")
                    .font(.callout.weight(.semibold))
            }
            PlayerLine(played: screen.playedFraction, local: screen.localFraction, over: over,
                       hint: phrases.player.lineHint, place: screen.positionText,
                       point: { model.point(at: $0.map { $0 * screen.duration }) },
                       drag: { model.drag(to: $0 * screen.duration) },
                       drop: { model.drop() })
            HStack(spacing: 8) {
                ForEach(screen.controls, id: \.self) { control in
                    Button { model.press(control) } label: {
                        face(of: control)
                            .font(.callout.weight(.semibold))
                            .padding(.horizontal, control == .playPause ? 0 : 12)
                            .frame(minWidth: 36, minHeight: 34)
                            .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(words(control))
                    .accessibilityLabel(words(control))
                    if control == .playPause {
                        Text(clock)
                            .font(.callout)
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.9))
                            .padding(.horizontal, 6)
                        Spacer(minLength: 0)
                    }
                }
                if let sound = screen.sound { level(sound) }
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 60)
        .padding(.bottom, 18)
        .background {
            LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
        }
    }

    /// What stands over the line, and where along it: the scene under
    /// the pointer while it points, the one over the knob while it is
    /// held.
    private var over: PlayerLine.Over? {
        guard screen.duration > 0 else { return nil }
        if let pointed = screen.pointed {
            return .init(fraction: pointed.position / screen.duration, time: pointed.positionText, scene: pointed.scene)
        }
        if let aim = screen.aim {
            return .init(fraction: aim.position / screen.duration, time: screen.positionText, scene: screen.scene)
        }
        return nil
    }

    /// The sound: silent or not, and how loud. A television has its own
    /// remote for it; a Mac's player has these.
    private func level(_ sound: Sound) -> some View {
        HStack(spacing: 6) {
            Button { model.toggleMute() } label: {
                Image(systemName: sound.isMuted || sound.level == 0 ? "speaker.slash.fill" : "speaker.fill")
                    .font(.callout.weight(.semibold))
                    .frame(width: 30, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(sound.isMuted ? phrases.player.unmute : phrases.player.mute)
            .accessibilityIdentifier("player.mute")
            .accessibilityLabel(sound.isMuted ? phrases.player.unmute : phrases.player.mute)
            Slider(value: Binding(get: { sound.heard }, set: { model.setSound(level: $0) }), in: 0...1) { editing in
                if !editing { model.soundChosen() }
            }
            .controlSize(.small)
            .tint(.white)
            .frame(width: 92)
            .accessibilityIdentifier("player.sound")
            .accessibilityLabel(phrases.player.volume)
            .accessibilityValue(sound.isMuted ? phrases.player.mute : "\(sound.percent)%")
        }
        .padding(.leading, 6)
    }

    /// Play and pause is its symbol alone; the others say what they are.
    @ViewBuilder
    private func face(of control: PlayerScreen.Control) -> some View {
        if control == .playPause {
            Image(systemName: symbol(control))
        } else {
            Label(words(control), systemImage: symbol(control))
        }
    }

    /// "16:22 · 31 min left"
    private var clock: String {
        [screen.positionText, screen.leftText(in: phrases.player) ?? screen.durationText].joined(separator: "  ·  ")
    }

    private func words(_ control: PlayerScreen.Control) -> String {
        switch control {
        case .playPause: return screen.phase == .paused ? phrases.player.play : phrases.player.pause
        case .skipIntro: return phrases.player.skipIntro
        case .skipRecap: return phrases.player.skipRecap
        case .nextEpisode: return phrases.player.nextEpisode
        case .subtitles: return phrases.player.subtitles
        case .audio: return phrases.player.audio
        }
    }

    private func symbol(_ control: PlayerScreen.Control) -> String {
        switch control {
        case .playPause: return screen.phase == .paused ? "play.fill" : "pause.fill"
        case .skipIntro, .skipRecap: return "forward.fill"
        case .nextEpisode: return "forward.end.fill"
        case .subtitles: return "captions.bubble.fill"
        // Which sound of the file's, not how loud: the speaker is the level's.
        case .audio: return "waveform"
        }
    }
}

/// The file as a line: what has played, and behind it what is already on
/// this Mac. A pointer over it is shown the scene there; pressed, it
/// has the knob, which goes with it until it is let go, on the line or
/// off it; a click is a knob taken and let go in one place. Each place
/// is said as a part of the line, 0 to 1.
struct PlayerLine: View {
    /// What stands over the line: where, its time, and the scene there.
    struct Over: Equatable {
        let fraction: Double
        let time: String
        let scene: ScenePicture?
    }

    let played: Double
    let local: Double?
    let over: Over?
    /// Read aloud for the line, and where the play is on it.
    let hint: String
    let place: String
    /// The pointer is over that place; nil: it left the line.
    let point: (Double?) -> Void
    let drag: (Double) -> Void
    let drop: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width
            let reached = max(6, wide * played)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.22))
                if let local {
                    Capsule().fill(.white.opacity(0.45))
                        .frame(width: wide * min(1, max(0, local)))
                }
                Capsule().fill(Brand.accent)
                    .frame(width: reached)
                Circle().fill(.white)
                    .frame(width: 14, height: 14)
                    .shadow(color: .black.opacity(0.6), radius: 4, y: 2)
                    .offset(x: reached - 7)
            }
            .frame(height: 6)
            .frame(maxHeight: .infinity)
            // The whole height of the line's room takes the pointer, not its six points.
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                guard wide > 0 else { return }
                switch phase {
                case .active(let place): point(min(1, max(0, place.x / wide)))
                case .ended: point(nil)
                }
            }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { held in
                    guard wide > 0 else { return }
                    drag(min(1, max(0, held.location.x / wide)))
                }
                .onEnded { _ in drop() })
            // The line is one thing to whoever cannot see it; what stands
            // over it is another, beside it.
            .accessibilityElement()
            .accessibilityIdentifier("player.line")
            .accessibilityLabel(hint)
            .accessibilityValue(place)
            .overlay(alignment: .topLeading) {
                if let over {
                    // Over its place and above the line, by its own size,
                    // and no further than the line's two ends.
                    let high = SceneOverLine.height(of: over.scene)
                    let middle = wide * min(1, max(0, over.fraction))
                    SceneOverLine(scene: over.scene, time: over.time)
                        .frame(width: SceneOverLine.width, height: high, alignment: .bottom)
                        .offset(x: min(max(0, middle - SceneOverLine.width / 2), max(0, wide - SceneOverLine.width)),
                                y: -high - 6)
                }
            }
        }
        .frame(height: 22)
    }
}
