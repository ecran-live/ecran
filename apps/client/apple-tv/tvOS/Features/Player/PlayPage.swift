import Domain
import Presentation
import SwiftUI

/// "Play this", from the press to the picture: the app first finds a
/// version of the film or episode (nobody picks one), then the player
/// takes the screen. A version that does not start is left for another
/// here: the player that waited on it goes, and the next one comes.
struct PlayPage: View {
    let link: ServerLink
    @State private var launch: LaunchModel
    @State private var parts: PlayerParts?
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openRoute) private var openRoute

    init(launch: LaunchModel, link: ServerLink) {
        self.link = link
        _launch = State(initialValue: launch)
    }

    var body: some View {
        ZStack {
            if let parts {
                PlayerPage(parts: parts, script: dependencies.options.presses) { request in
                    Task { await launch.tryAnother(than: request) }
                }
            } else {
                LaunchView(intent: launch.intent, state: launch.state,
                           retry: { Task { await launch.retry() } },
                           versions: { openRoute.replace(.versions(title: launch.intent.title, episode: launch.intent.episode)) },
                           back: { dismiss() })
            }
        }
        .task { await launch.run() }
        .onChange(of: launch.state, initial: true) { _, state in
            if case .ready(let request) = state {
                if parts == nil { parts = dependencies.player(for: request, on: link) }
            } else {
                // Another version is being found: the play that waited
                // on the one before it is over.
                parts = nil
            }
        }
        // A server that takes this Apple TV back meanwhile is told of
        // once the play is over, not over the picture.
        .onChange(of: parts != nil) { _, plays in
            if plays { dependencies.session.playBegan() } else { dependencies.session.playEnded() }
        }
        .onDisappear { dependencies.session.playEnded() }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Before the player: the title's artwork, and what the app is doing
/// about it; or why there is nothing to play, with what can be done.
private struct LaunchView: View {
    @Environment(\.phrases) private var phrases
    let intent: PlayIntent
    let state: LaunchModel.State
    let retry: () -> Void
    let versions: () -> Void
    let back: () -> Void

    var body: some View {
        switch state {
        case .finding, .ready:
            finding(phrases.player.findingTheBestVersion)
        case .findingAnother:
            finding(phrases.player.tryingAnother)
        case .nothing:
            message(phrases.player.nothingToPlayYet, phrases.player.serverHasNoVersion)
        case .noneStarted(let tried):
            message(phrases.player.thisIsNotStarting,
                    tried == 1 ? phrases.player.theOneVersionDidNotStart : phrases.player.noneStarted(of: tried))
        case .failed(let why):
            message(phrases.player.serverNotAsked, why)
        }
    }

    private func content(_ status: String, _ patience: String? = nil) -> StartCurtainContent {
        .init(title: intent.title, heading: intent.heading,
              episodeLine: intent.episode.map { [$0.place, $0.name].compactMap { $0 }.joined(separator: " · ") },
              status: status, patience: patience)
    }

    /// The same curtain as the file's own loading: one screen from the
    /// press to the picture.
    private func finding(_ words: String) -> some View {
        StartCurtain(content: content(words))
    }

    private func message(_ headline: String, _ detail: String) -> some View {
        StartCurtain(content: content(headline, detail), kind: .message, covers: true) {
            HStack(spacing: 22) {
                Button(phrases.common.tryAgain, action: retry).buttonStyle(PillButtonStyle(prominent: true))
                Button(phrases.player.otherVersions, action: versions).buttonStyle(PillButtonStyle())
                Button(phrases.player.goBack, action: back).buttonStyle(PillButtonStyle())
            }
            .padding(.top, 18)
        }
    }
}
