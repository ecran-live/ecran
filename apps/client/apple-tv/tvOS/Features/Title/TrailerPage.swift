import AVKit
import Domain
import Presentation
import SwiftUI

/// A title's trailer, asked for with the "Trailer" button of its page:
/// over the whole screen, with its sound, in the system's own player
/// (its bar, its play/pause, its scrubbing). Menu goes back to the
/// title; at its end it goes back by itself.
///
/// The player's bar says whose trailer it is and how sharp ("Trailer ·
/// 1080p": the file's own picture, named by the model), and where the
/// file has English subtitles they are on from the start; the bar's own
/// subtitles button turns them off, or to another language of the file.
///
/// The file is the server's (the first time a trailer is asked for,
/// the server fetches it: some seconds, which the player waits out);
/// one that cannot be had is said in a sentence.
struct TrailerPage: View {
    @Environment(\.phrases) private var phrases
    @State private var model: TrailerPageModel
    @State private var playback = TrailerPlayback()
    @Environment(\.dismiss) private var dismiss

    init(model: TrailerPageModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch playback.state {
            case .failed:
                StatusNote(kind: .message, headline: phrases.title.trailerNotPlayed, detail: phrases.title.trailerNotGot(of: model.name))
            case .waiting, .playing:
                VideoPlayer(player: playback.player)
                    .ignoresSafeArea()
                    .accessibilityIdentifier("title.trailer")
                if playback.state == .waiting {
                    StatusNote(kind: .waiting, headline: phrases.title.gettingTheTrailer)
                        .allowsHitTesting(false)
                }
            case .ended:
                EmptyView()
            }
        }
        // For the remote's test: what the trailer turned out to be.
        .overlay(alignment: .topLeading) {
            Color.clear.frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("title.trailer.facts")
                .accessibilityLabel(model.byline + (model.subtitles.map(phrases.title.withSubtitles) ?? ""))
        }
        .onAppear { playback.start(model) }
        .onDisappear { playback.stop() }
        .onChange(of: playback.state) { _, state in
            if state == .ended { dismiss() }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// The system's player for one trailer, and what became of it.
@MainActor
@Observable
final class TrailerPlayback {
    enum State {
        /// Nothing to show yet: the server may be fetching it.
        case waiting
        case playing
        case ended
        case failed
    }

    private(set) var state = State.waiting
    @ObservationIgnored let player = AVPlayer()
    @ObservationIgnored private var opening: Task<Void, Never>?
    @ObservationIgnored private var watching: [NSKeyValueObservation] = []
    @ObservationIgnored private var hearing: [any NSObjectProtocol] = []

    func start(_ model: TrailerPageModel) {
        guard opening == nil else { return }
        // Which subtitles are on is the model's word, not the system's
        // settings': the bar's own button still changes them.
        player.appliesMediaSelectionCriteriaAutomatically = false
        let asset = AVURLAsset(url: model.trailer.file)
        opening = Task { [weak self] in
            // What the file is, before it plays: its picture's size and
            // its subtitles, from the index at its front. Where the
            // server has to fetch the trailer first, this is that wait.
            let size = try? await asset.loadTracks(withMediaType: .video).first?.load(.naturalSize)
            let group = try? await asset.loadMediaSelectionGroup(for: .legible)
            guard let self, !Task.isCancelled else { return }
            let item = AVPlayerItem(asset: asset)
            if let size {
                let options = group?.options ?? []
                let tracks = options.enumerated().map { index, option in
                    MediaTrack(kind: .subtitles, id: index, language: option.extendedLanguageTag ?? option.locale?.identifier,
                               name: option.displayName,
                               isForced: option.hasMediaCharacteristic(.containsOnlyForcedSubtitles),
                               isForHardOfHearing: option.hasMediaCharacteristic(.describesMusicAndSoundForAccessibility))
                }
                let on = model.opened(width: Int(size.width.rounded()), height: Int(size.height.rounded()), subtitles: tracks)
                if let group { item.select(on.map { options[$0.id] }, in: group) }
            }
            item.externalMetadata = [Self.words(.commonIdentifierTitle, model.name),
                                     Self.words(.iTunesMetadataTrackSubTitle, model.byline)]
            self.play(item, of: model)
        }
    }

    private func play(_ item: AVPlayerItem, of model: TrailerPageModel) {
        watching.append(item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let status = item.status
            Task { @MainActor in
                guard let self, self.state == .waiting else { return }
                if status == .readyToPlay { self.state = .playing }
                if status == .failed { self.fail(model) }
            }
        })
        let centre = NotificationCenter.default
        hearing.append(centre.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.state != .ended else { return }
                model.played()
                self.state = .ended
            }
        })
        hearing.append(centre.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.fail(model) }
        })
        player.replaceCurrentItem(with: item)
        player.play()
    }

    private func fail(_ model: TrailerPageModel) {
        guard state != .failed else { return }
        model.failed()
        state = .failed
    }

    func stop() {
        opening?.cancel()
        watching.forEach { $0.invalidate() }
        watching = []
        hearing.forEach(NotificationCenter.default.removeObserver)
        hearing = []
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    /// One line for the player's bar.
    private static func words(_ identifier: AVMetadataIdentifier, _ text: String) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = identifier
        item.value = text as NSString
        item.extendedLanguageTag = "und"
        return item
    }
}
