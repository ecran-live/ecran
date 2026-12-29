import Domain
import Phrasebook
import Presentation
import Testing

@MainActor
@Suite struct PlayMenuTests {
    private static let phrases = Phrasebook.of(.english, on: .mac)
    private static let film = Title(id: "tt0063350", kind: .film, name: "A film")

    private static func playing(_ change: (inout PlayerScreen) -> Void = { _ in }) -> PlayerScreen {
        var screen = PlayerScreen(heading: "A film", title: film)
        screen.phase = .playing
        screen.canDo = [.playPause, .subtitles, .audio]
        screen.tracks = PlayerScreen.TrackMenu(subtitles: [], audio: [], summary: "")
        change(&screen)
        return screen
    }

    private static func items(_ menu: PlayMenu) -> [PlayMenu.Item] {
        [menu.playPause, menu.back, menu.forward, menu.skip, menu.nextEpisode, menu.watchTheCredits, menu.subtitles, menu.audio,
         menu.fill, menu.whole, menu.volumeUp, menu.volumeDown, menu.mute, menu.leave]
    }

    @Test func withNoPlayEveryItemIsThereAndDimmed() {
        let menu = PlayMenu(of: nil, in: Self.phrases)
        #expect(Self.items(menu).allSatisfy { !$0.isLive && !$0.words.isEmpty })
        #expect(menu.playPause.words == "Pause" && menu.skip.words == "Skip Intro" && menu.mute.words == "Mute")
    }

    @Test func beforeThePictureOnlyLeavingIsLive() {
        let menu = PlayMenu(of: PlayerScreen(heading: "A film", title: Self.film), in: Self.phrases)
        #expect(menu.leave.isLive)
        #expect(Self.items(menu).filter(\.isLive) == [menu.leave])
    }

    @Test func aPlayThatGoesCanBePausedMovedFilledAndLeft() {
        let menu = PlayMenu(of: Self.playing(), in: Self.phrases)
        #expect(menu.playPause == .init(words: "Pause", isLive: true))
        #expect(menu.back == .init(words: "Back 10 Seconds", isLive: true) && menu.forward == .init(words: "Forward 10 Seconds", isLive: true))
        #expect(menu.subtitles.isLive && menu.audio.isLive)
        #expect(menu.fill == .init(words: "Fill the Screen", isLive: true) && menu.whole == .init(words: "Show the Whole Picture", isLive: true))
        #expect(menu.leave == .init(words: "Leave", isLive: true))
        // Nothing to skip, no next episode, no credits counting down.
        #expect(!menu.skip.isLive && !menu.nextEpisode.isLive && !menu.watchTheCredits.isLive)
    }

    @Test func aPausedPlaySaysPlay() {
        let menu = PlayMenu(of: Self.playing { $0.phase = .paused }, in: Self.phrases)
        #expect(menu.playPause == .init(words: "Play", isLive: true))
    }

    @Test func whatCanBeSkippedIsNamed() {
        let intro = PlayMenu(of: Self.playing { $0.canDo.append(.skipIntro) }, in: Self.phrases)
        #expect(intro.skip == .init(words: "Skip Intro", isLive: true))
        let recap = PlayMenu(of: Self.playing { $0.canDo.append(.skipRecap) }, in: Self.phrases)
        #expect(recap.skip == .init(words: "Skip Recap", isLive: true))
    }

    @Test func theNextEpisodeAndItsCredits() {
        let next = PlayerScreen.NextCard(intent: PlayIntent(title: Self.film), startsIn: 8)
        let menu = PlayMenu(of: Self.playing { $0.canDo.append(.nextEpisode); $0.next = next }, in: Self.phrases)
        #expect(menu.nextEpisode.isLive && menu.watchTheCredits.isLive)
        // An offer that does not count down has no credits to be let play.
        let still = PlayMenu(of: Self.playing { $0.next = PlayerScreen.NextCard(intent: PlayIntent(title: Self.film)) }, in: Self.phrases)
        #expect(!still.watchTheCredits.isLive)
    }

    @Test func theTracksAreDimmedUntilTheFileSaidThem() {
        let menu = PlayMenu(of: Self.playing { $0.tracks = nil }, in: Self.phrases)
        #expect(!menu.subtitles.isLive && !menu.audio.isLive)
    }

    @Test func theSoundIsLiveOnlyWhereTheAppHasASayInIt() {
        let without = PlayMenu(of: Self.playing(), in: Self.phrases)
        #expect(!without.volumeUp.isLive && !without.volumeDown.isLive && !without.mute.isLive)
        let with = PlayMenu(of: Self.playing { $0.sound = Sound(level: 0.5) }, in: Self.phrases)
        #expect(with.volumeUp.isLive && with.volumeDown.isLive && with.mute == .init(words: "Mute", isLive: true))
        let silenced = PlayMenu(of: Self.playing { $0.sound = Sound(level: 0.5, isMuted: true) }, in: Self.phrases)
        #expect(silenced.mute == .init(words: "Unmute", isLive: true))
    }

    @Test func aMenusItemIsWrittenAsItsLanguageWritesOne() {
        let romanian = PlayMenu(of: Self.playing(), in: Phrasebook.of(.romanian, on: .iPad))
        #expect(romanian.fill.words == "Umple ecranul" && romanian.leave.words == "Ieși" && romanian.back.words == "Înapoi 10 secunde")
    }
}
