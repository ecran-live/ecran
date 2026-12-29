import Phrasebook

/// What a play's menu offers at this moment, on a device that has a
/// menu bar or a list of an app's keys: each item's words, and whether
/// it can be used now.
///
/// **An item that cannot be used is dimmed, never hidden**, so every
/// item is here whatever plays, and with no play at all: a menu that
/// lost its items would have no place for their keys. Which item is
/// which key, and how a menu is drawn, is each app's own.
public struct PlayMenu: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let words: String
        /// Whether it can be used now; else it stands dimmed.
        public let isLive: Bool

        public init(words: String, isLive: Bool) {
            self.words = words
            self.isLive = isLive
        }
    }

    /// "Pause" while it plays, "Play" while it is paused.
    public let playPause: Item
    /// Ten seconds back, and on.
    public let back: Item
    public let forward: Item
    /// Past the intro, or past the recap while one plays.
    public let skip: Item
    public let nextEpisode: Item
    /// While the next episode counts down in the credits: let them play.
    public let watchTheCredits: Item
    /// The lists to choose from; dimmed where the file has nothing to
    /// choose among, or no picture yet.
    public let subtitles: Item
    public let audio: Item
    /// The film covering the screen, or whole again: which of the two
    /// the item says is the page's to know, since the page keeps it.
    public let fill: Item
    public let whole: Item
    /// The sound's level, on a device whose app has a say in it; all
    /// three dimmed on one whose own keys have the sound.
    public let volumeUp: Item
    public let volumeDown: Item
    /// "Mute", or "Unmute" while it is silenced.
    public let mute: Item
    /// The play left for the page it was opened from.
    public let leave: Item

    /// `screen`: what the play that has the window shows; nil: no play
    /// has it, and every item is dimmed.
    @MainActor
    public init(of screen: PlayerScreen?, in phrases: Phrasebook) {
        let can = Set(screen?.canDo ?? [])
        let moves = can.contains(.playPause)
        let hasPicture = screen?.phase.hasPicture == true
        let player = phrases.player
        let menus = phrases.menus
        playPause = Item(words: screen?.phase == .paused ? player.play : player.pause, isLive: moves)
        back = Item(words: menus.back(seconds: Int(PlayerModel.step)), isLive: moves)
        forward = Item(words: menus.forward(seconds: Int(PlayerModel.step)), isLive: moves)
        skip = Item(words: can.contains(.skipRecap) ? menus.skipRecap : menus.skipIntro,
                    isLive: can.contains(.skipIntro) || can.contains(.skipRecap))
        nextEpisode = Item(words: menus.nextEpisode, isLive: can.contains(.nextEpisode))
        watchTheCredits = Item(words: menus.watchTheCredits, isLive: screen?.next?.startsIn != nil && hasPicture)
        subtitles = Item(words: player.subtitles, isLive: can.contains(.subtitles) && screen?.tracks != nil)
        audio = Item(words: player.audio, isLive: can.contains(.audio) && screen?.tracks != nil)
        fill = Item(words: menus.fillTheScreen, isLive: hasPicture)
        whole = Item(words: menus.showTheWholePicture, isLive: hasPicture)
        let sound = screen?.sound
        volumeUp = Item(words: menus.volumeUp, isLive: sound != nil)
        volumeDown = Item(words: menus.volumeDown, isLive: sound != nil)
        mute = Item(words: sound?.isMuted == true ? player.unmute : player.mute, isLive: sound != nil)
        leave = Item(words: menus.leaveThePlay, isLive: screen != nil)
    }
}
