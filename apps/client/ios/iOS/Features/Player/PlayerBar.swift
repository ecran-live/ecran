import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The bar over the picture: after a tap, for a few seconds, and for as
/// long as the play is paused. At the top, the way out, what is playing,
/// and the button that fills the screen with the film or shows it
/// whole. In the middle, three large buttons: ten seconds back, play
/// and pause, ten seconds forward. At the foot, the line of the file
/// with what of it is already on this device, to drag; where the play
/// is and what is left; and a button for each other thing the player
/// can do now.
///
/// **It has no level of sound**: that is the device's own buttons'.
/// **Where the bar has nothing, a tap falls through to the picture**,
/// which takes the bar away.
struct PlayerBar: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen
    let model: PlayerModel
    /// The film covers the screen now.
    let fills: Bool
    let toggleFill: () -> Void
    /// The versions of what plays are asked for.
    let versions: () -> Void
    let leave: () -> Void

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                head
                Spacer(minLength: 0)
                foot
            }
            middle
        }
    }

    private var head: some View {
        HStack(alignment: .center, spacing: 12) {
            RoundButton(symbol: "chevron.down", name: phrases.player.goBack, action: leave)
                .accessibilityIdentifier("player.leave")
            VStack(alignment: .leading, spacing: 1) {
                Text(screen.title?.name ?? screen.heading)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                if let line = screen.episodeLine {
                    Text(line)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            RoundButton(symbol: fills ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                        name: fills ? phrases.player.showTheWholePicture : phrases.player.fillTheScreen, action: toggleFill)
                .accessibilityIdentifier("player.fill")
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 36)
        .background {
            LinearGradient(colors: [.black.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    /// Ten seconds back, play and pause, ten seconds forward: what a
    /// double tap at a side does, and a tap could not.
    private var middle: some View {
        HStack(spacing: 44) {
            RoundButton(symbol: "gobackward.10", name: phrases.player.tenSecondsBack, size: 56) {
                model.seek(by: -PlayerModel.step)
            }
            .accessibilityIdentifier("player.back10")
            RoundButton(symbol: screen.phase == .paused ? "play.fill" : "pause.fill",
                        name: screen.phase == .paused ? phrases.player.play : phrases.player.pause, size: 76) {
                model.press(.playPause)
            }
            .accessibilityIdentifier("player.playpause")
            RoundButton(symbol: "goforward.10", name: phrases.player.tenSecondsForward, size: 56) {
                model.seek(by: PlayerModel.step)
            }
            .accessibilityIdentifier("player.forward10")
        }
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 2) {
            if screen.phase == .paused {
                Label(phrases.player.paused, systemImage: "pause.fill")
                    .font(.footnote.weight(.semibold))
                    .padding(.bottom, 2)
            }
            PlayerLine(played: screen.playedFraction, local: screen.localFraction, over: over,
                       hint: phrases.player.lineHint, place: screen.positionText,
                       drag: { model.drag(to: $0 * screen.duration) },
                       drop: { model.drop() },
                       point: { model.point(at: $0.map { $0 * screen.duration }) })
            HStack(spacing: 6) {
                Text(clock)
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                    .accessibilityIdentifier("player.clock")
                Spacer(minLength: 4)
                // With their names where there is room for them, and as
                // their pictures alone in a window that is narrow.
                ViewThatFits(in: .horizontal) {
                    buttons(named: true)
                    buttons(named: false)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 40)
        .padding(.bottom, 8)
        .background {
            LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    /// What the foot offers beside the line. Past the intro or the
    /// recap is the corner's own offer and is not said twice. A play of
    /// something the catalogue knows has versions to list.
    private func buttons(named: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(screen.controls.filter { $0 == .nextEpisode || $0 == .subtitles || $0 == .audio }, id: \.self) { control in
                Button { model.press(control) } label: { face(words(control), symbol(control), named: named) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(words(control))
                    .accessibilityIdentifier(name(control))
            }
            if screen.title != nil {
                Button(action: versions) { face(phrases.versions.versions, "square.stack", named: named) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(phrases.versions.versions)
                    .accessibilityIdentifier("player.versions")
            }
        }
    }

    private func face(_ words: String, _ symbol: String, named: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
            if named { Text(words).lineLimit(1).fixedSize() }
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 10)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }

    /// What stands over the line, and where along it: the scene under
    /// a pointer while it points, the one over the knob while a finger
    /// or a pointer holds it.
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
        // Which sound of the file's, not how loud.
        case .audio: return "waveform"
        }
    }

    private func name(_ control: PlayerScreen.Control) -> String {
        switch control {
        case .playPause: return "player.playpause"
        case .skipIntro, .skipRecap: return "player.skip"
        case .nextEpisode: return "player.next"
        case .subtitles: return "player.subtitles"
        case .audio: return "player.audio"
        }
    }
}

/// The file as a line: what has played, and behind it what is already on
/// this device. A finger anywhere in its band has the knob, which goes
/// with it until it lifts, on the line or off it, with the scene at that
/// place over it; a tap is a knob taken and let go in one place. Each
/// place is said as a part of the line, 0 to 1.
///
/// **The band a finger takes it by is 44 points high**, though the line
/// drawn in it is six: a finger is not a pointer.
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
    let drag: (Double) -> Void
    let drop: () -> Void
    /// A pointer is over the line at that share of it, or has left it (nil).
    var point: (Double?) -> Void = { _ in }

    /// A finger holds the knob: it is drawn larger.
    @State private var held = false

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width
            let reached = max(6, wide * played)
            let knob: CGFloat = held ? 24 : 16
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.22))
                if let local {
                    Capsule().fill(.white.opacity(0.45))
                        .frame(width: wide * min(1, max(0, local)))
                }
                Capsule().fill(Brand.accent)
                    .frame(width: reached)
                Circle().fill(.white)
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.6), radius: 4, y: 2)
                    .offset(x: reached - knob / 2)
            }
            .frame(height: 6)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { finger in
                    guard wide > 0 else { return }
                    held = true
                    drag(min(1, max(0, finger.location.x / wide)))
                }
                .onEnded { _ in
                    held = false
                    drop()
                })
            // A pointer over the line is shown the scene at that place.
            .onContinuousHover { phase in
                switch phase {
                case .active(let place): if wide > 0, !held { point(min(1, max(0, place.x / wide))) }
                case .ended: point(nil)
                }
            }
            .animation(.easeOut(duration: 0.12), value: held)
            // The line is one thing to whoever cannot see it; what stands
            // over it is another, beside it.
            .accessibilityElement()
            .accessibilityIdentifier("player.line")
            .accessibilityLabel(hint)
            .accessibilityValue(place)
            .overlay(alignment: .topLeading) {
                if let over {
                    // Over its place and above the finger, by its own size,
                    // and no further than the line's two ends.
                    let high = SceneOverLine.height(of: over.scene)
                    let middle = wide * min(1, max(0, over.fraction))
                    SceneOverLine(scene: over.scene, time: over.time)
                        .frame(width: SceneOverLine.width, height: high, alignment: .bottom)
                        .offset(x: min(max(0, middle - SceneOverLine.width / 2), max(0, wide - SceneOverLine.width)),
                                y: -high - 2)
                }
            }
        }
        .frame(height: 44)
    }
}
