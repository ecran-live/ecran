import Presentation
import SwiftUI

/// The bar over the picture, and everything the remote can do in a
/// play: on a pause, and for a few seconds after a press. What is
/// playing is at the top, with the subtitles and the sound that are on
/// and, under them, the connection's numbers in their panel (unless
/// the settings hide them). At the bottom, the line of the file with
/// what of it is already on this Apple TV, and a row of buttons: play or pause,
/// past the intro while it plays, the next episode, the subtitles, the
/// sound. The focus is on the line or on a button; on the line, left and
/// right go 10 s back and forward, held down they run the knob along it
/// until they are let go, with the scene it has run to in a small
/// picture over it, and the centre pauses and plays.
///
/// It is drawn, not pressed: where the focus is and what a press there
/// does is the model's (`PlayerModel.move`, `select`), so the picture
/// keeps the remote and the system's focus has nowhere to wander.
struct PlayerControls: View {
    @Environment(\.phrases) private var phrases
    let screen: PlayerScreen
    /// The connection's numbers, in their panel at the top right.
    var showsConnection = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 16) {
                if screen.phase == .paused {
                    Label(phrases.player.paused, systemImage: "pause.fill")
                        .font(.system(size: 27, weight: .semibold))
                }
                line
                HStack(alignment: .firstTextBaseline, spacing: 24) {
                    Text(screen.positionText)
                        .monospacedDigit()
                    Spacer()
                    Text(screen.leftText(in: phrases.player) ?? screen.durationText)
                        .monospacedDigit()
                }
                // Read from the sofa: where the play is and what is left
                // of it are the bar's largest words after the name.
                .font(.system(size: 38, weight: .semibold))
                buttons
                    .padding(.top, 10)
            }
            .padding(.horizontal, Layout.gutter)
            .padding(.top, 120)
            .padding(.bottom, 54)
            .background {
                LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.15), value: screen.barFocus)
    }

    private var heading: some View {
        HStack(alignment: .top, spacing: 40) {
            VStack(alignment: .leading, spacing: 8) {
                Text(screen.title?.name ?? screen.heading)
                    .font(.system(size: 40, weight: .bold))
                    .lineLimit(1)
                if let line = screen.episodeLine {
                    Text(line)
                        .font(.system(size: 27, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 22) {
                if let tracks = screen.tracks {
                    Text(tracks.summary)
                        .font(.system(size: 25, weight: .medium))
                        .lineLimit(1)
                }
                if showsConnection, !screen.connection.isEmpty {
                    ConnectionPanel(facts: screen.connection)
                }
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, Layout.gutter)
        .padding(.top, 60)
        .padding(.bottom, 120)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(colors: [.black.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom)
        }
    }

    /// The line of the file, between what left and right do on it,
    /// drawn at its ends: bright, and with a knob where the play is,
    /// while it has the focus. While one of them is held down the knob
    /// runs that way, and that end says so.
    private var line: some View {
        let hasFocus = screen.barFocus == .line
        let held = screen.aim?.isForward
        return HStack(spacing: 18) {
            end(held == false ? "backward.fill" : "gobackward.10", bright: hasFocus && held != true)
            ProgressTrack(played: screen.playedFraction, local: screen.localFraction, hasFocus: hasFocus)
                .frame(height: hasFocus ? 14 : 8)
                .overlay(alignment: .topLeading) { scene }
            end(held == true ? "forward.fill" : "goforward.10", bright: hasFocus && held != false)
        }
        .frame(height: 40)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(phrases.player.lineHint)
        .accessibilityValue(screen.positionText)
        .accessibilityIdentifier("player.line")
        .accessibilityAddTraits(hasFocus ? .isSelected : [])
    }

    /// While an arrow is held: the scene the knob has run to, over the
    /// knob, and no further out than the line's own ends.
    private var scene: some View {
        GeometryReader { geometry in
            if let picture = screen.scene {
                let view = SceneOverKnob(scene: picture)
                let left = geometry.size.width * screen.playedFraction - SceneOverKnob.width / 2
                view.offset(x: min(max(0, left), max(0, geometry.size.width - SceneOverKnob.width)),
                            y: -(view.height + SceneOverKnob.gap))
            }
        }
    }

    private func end(_ symbol: String, bright: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 30, weight: .semibold))
            .frame(width: 44)
            .foregroundStyle(.white.opacity(bright ? 1 : 0.3))
    }

    private var buttons: some View {
        HStack(spacing: 22) {
            ForEach(screen.controls, id: \.self) { control in
                let hasFocus = screen.barFocus == .control(control)
                Label(words(control), systemImage: symbol(control))
                    .font(.system(size: 27, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 30)
                    .frame(height: 68)
                    .foregroundStyle(hasFocus ? Color.black : Color.white)
                    .background(hasFocus ? Color.white : Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))
                    .scaleEffect(hasFocus ? 1.07 : 1)
                    .shadow(color: .black.opacity(hasFocus ? 0.5 : 0), radius: 18, y: 10)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(words(control))
                    .accessibilityAddTraits(hasFocus ? [.isButton, .isSelected] : .isButton)
            }
        }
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
        case .audio: return "speaker.wave.2.fill"
        }
    }
}

/// The file as a line: what has played, and behind it what is local.
/// Under the focus, a knob where the play is.
private struct ProgressTrack: View {
    let played: Double
    let local: Double?
    let hasFocus: Bool

    var body: some View {
        GeometryReader { geometry in
            let reached = max(8, geometry.size.width * played)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                if let local {
                    Capsule().fill(.white.opacity(0.45))
                        .frame(width: geometry.size.width * local)
                }
                Capsule().fill(Brand.accent)
                    .frame(width: reached)
                if hasFocus {
                    Circle().fill(.white)
                        .frame(width: 34, height: 34)
                        .shadow(color: .black.opacity(0.6), radius: 8, y: 3)
                        .offset(x: reached - 17)
                        .frame(height: geometry.size.height)
                }
            }
        }
    }
}
