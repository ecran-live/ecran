import Domain
import Phrasebook

/// What the player's screen shows. The screen says what it waits on, in
/// sentences; while a file simply plays it says nothing.
public struct PlayerScreen: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// Nothing of the file is known yet.
        case opening
        /// The start gate: the first frame is held until enough is ahead.
        case startGate
        case playing
        case paused
        /// A stall: the picture is frozen and nobody asked for it.
        case stalled
        /// The wait right after a seek.
        case seeking
        case ended
        /// The play cannot go on; `status` says why.
        case failed

        /// The file's own picture is on the screen.
        public var hasPicture: Bool {
            switch self {
            case .playing, .paused, .stalled, .seeking: return true
            case .opening, .startGate, .ended, .failed: return false
            }
        }
    }

    public var heading: String
    /// What is playing, for the artwork before the picture and the bar
    /// over it: the film or the series, and the episode's own name.
    public var title: Title?
    public var episode: Episode?
    public var phase = Phase.opening
    /// The sentence the screen owes in this phase, when it owes one, as
    /// somebody on the sofa would say it.
    public var status: String?
    /// Why a play cannot go on, in the engine's exact words, for the
    /// small print under the sentence. Nil in every other phase: a
    /// wait's exact words are among `connection`.
    public var detail: String?
    /// Before playback: how far the start gate has filled, 0 to 1.
    public var loading: Double?
    /// Before playback, once the start has taken longer than a start
    /// does: a sentence that says so, kindly. Nil until then.
    public var patience: String?
    /// The connection in numbers, for whoever runs the server: never
    /// among the words above, which are the household's.
    public var connection: [ConnectionFact] = []
    /// The file's own picture is on the screen (held, before playback).
    public var firstFrameShown = false
    /// The episode that follows, once the screen offers it: in the
    /// corner while this file's credits play, where the file says where
    /// they begin (a press of the centre starts it at once); at the end
    /// of the file. Both with the seconds until it starts by itself.
    public var next: NextCard?

    public struct NextCard: Equatable, Sendable {
        public let intent: PlayIntent
        /// Nil in the credits once Menu chose to watch them, and while
        /// the seconds do not run there (a pause): nothing starts by
        /// itself then.
        public var startsIn: Int?
        /// What stops the seconds, as the screen says it under them:
        /// "Menu: watch the credits". Nil where no seconds run, and at
        /// the end of the file, whose card says it in its own words.
        public var stays: String?
        /// For a film: the collection it is the next film of ("The
        /// Avengers Collection"; empty where its keeper gave no name).
        /// Nil for an episode.
        public var collection: String?

        public init(intent: PlayIntent, startsIn: Int? = nil, stays: String? = nil, collection: String? = nil) {
            self.intent = intent
            self.startsIn = startsIn
            self.stays = stays
            self.collection = collection
        }

        /// The next film of a collection, which a film's end suggests:
        /// nothing of it starts by itself.
        public var isAFilm: Bool { intent.episode == nil }

        /// "S10 · E2 · The One Where Ross Is Fine"; for a film,
        /// "Avengers: Infinity War · 2018".
        public var line: String {
            guard !isAFilm else { return [intent.title.name, intent.title.year].compactMap { $0 }.joined(separator: " · ") }
            return [intent.episode?.place, intent.episode?.name].compactMap { $0 }.joined(separator: " · ")
        }
    }
    /// At the end of an episode, in place of the seconds to the next
    /// one: the sitting has been long and nobody has pressed anything,
    /// so the screen asks. Nil: nothing is asked.
    public var question: StillWatching?

    /// "Are you still watching?", with its two buttons. The focus is
    /// the model's, as in the bar: left and right move it, the centre
    /// takes what it is on.
    ///
    /// The same two buttons stand under the next film of a collection
    /// at a film's end (`isAFilm`), where they read
    /// "Play" and "Back" and nothing is asked: the film is suggested.
    public struct StillWatching: Equatable, Sendable {
        public enum Answer: Hashable, Sendable {
            /// The next episode.
            case goOn
            /// Out of the player, to the page it was opened from.
            case stop
        }

        /// The episode that waits for the answer.
        public let intent: PlayIntent
        public var focus: Answer
        /// For a film: the collection it is the next film of. Nil for
        /// an episode.
        public var collection: String?

        public init(intent: PlayIntent, focus: Answer = .goOn, collection: String? = nil) {
            self.intent = intent
            self.focus = focus
            self.collection = collection
        }

        /// The next film of a collection, suggested at a film's end.
        public var isAFilm: Bool { intent.episode == nil }

        /// "S10 · E2 · The One Where Ross Is Fine"
        public var line: String {
            [intent.episode?.place, intent.episode?.name].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// One line of the panel where the sound and the subtitles are chosen.
    public struct TrackOption: Equatable, Sendable, Identifiable {
        /// The track's number in the file; nil: none of them ("Off").
        public let track: Int?
        /// "English"
        public let label: String
        /// The small print: "5.1 · ac3 · Commentary".
        public let detail: String?
        public let isOn: Bool

        public init(track: Int?, label: String, detail: String?, isOn: Bool) {
            self.track = track
            self.label = label
            self.detail = detail
            self.isOn = isOn
        }

        /// The engine numbers a file's tracks from 1.
        public var id: Int { track ?? 0 }
    }

    /// What the file can be heard and read in.
    public struct TrackMenu: Equatable, Sendable {
        /// "Off" first; empty when the file has no subtitles at all.
        public var subtitles: [TrackOption]
        public var audio: [TrackOption]
        /// "Subtitles off · English audio", for the bar.
        public var summary: String
        /// How many of `subtitles`, from the top, are "Off" and the
        /// languages the household reads (`PreferredSubtitles`): a line
        /// is drawn under them. Nil: no line, the list is one piece.
        public var subtitlesLineAfter: Int?

        public init(subtitles: [TrackOption], audio: [TrackOption], summary: String, subtitlesLineAfter: Int? = nil) {
            self.subtitles = subtitles
            self.audio = audio
            self.summary = summary
            self.subtitlesLineAfter = subtitlesLineAfter
        }
    }

    /// Nil until the file is loaded and its tracks are known.
    public var tracks: TrackMenu?
    /// The panel is up: the remote moves in it, and Menu closes it.
    public var showsTracks = false
    /// The column of the panel the focus starts in: the one whose
    /// button opened it.
    public var tracksFocus = MediaTrack.Kind.subtitles
    /// How the subtitles are drawn, for the panel to mark.
    public var subtitleLook = SubtitleLook.standard
    /// The bar is over the picture, with its line and its buttons: on a
    /// pause, and for a few seconds after a press. The remote moves in
    /// it, and the subtitles are lifted clear of it meanwhile.
    public var showsBar = false

    /// A button of the bar. Everything the remote can do in a play is
    /// one of these, or the line over them: nothing is a press that
    /// the screen does not show.
    public enum Control: Hashable, Sendable {
        case playPause
        /// Only while the file's intro plays.
        case skipIntro
        /// Only while its recap does.
        case skipRecap
        /// Only where an episode follows.
        case nextEpisode
        /// The panel, on its subtitles: only in a file that has some.
        case subtitles
        /// The panel, on its sound.
        case audio
    }

    /// The bar's buttons, in their order; empty while the bar is down.
    public var controls: [Control] = []
    /// The shape the file's picture is shown in, its width over its
    /// height, once its first picture said: for a window that keeps the
    /// film's shape. Nil until then.
    public var pictureShape: Double?
    /// How loud the play is, for the bar's slider; nil on a device whose
    /// own remote has the sound, where the app shows nothing of it.
    public var sound: Sound?
    /// What the player can do now, in the bar's order, whether the bar
    /// is up or not: for what lists it somewhere else, as a menu bar
    /// does, where an item that cannot be used is dimmed. Empty while
    /// the file's picture is not on the screen.
    public var canDo: [Control] = []

    /// A place in the bar that the focus can be on.
    public enum BarFocus: Hashable, Sendable {
        /// The line of the file: left and right go 10 s back and
        /// forward, and held down run along it until they are let go;
        /// the centre pauses and plays.
        case line
        case control(Control)
        /// The corner's offer of the next episode, which stands over
        /// the bar while its seconds run: up from the line reaches it,
        /// and the centre then starts that episode at once.
        case nextOffer
    }

    /// Where the focus is in the bar. It starts on play/pause (back
    /// from the panel: on the button that opened it), and the arrows
    /// move it from there. The model's own, not the system's.
    public var barFocus = BarFocus.control(.playPause)

    /// The corner's offer of the next episode is what the centre of the
    /// remote takes: over the bare picture always, and in the bar once
    /// up from the line reached it. The offer is drawn as the button
    /// under the focus then, and as glass otherwise.
    public var nextOfferHasFocus: Bool {
        next != nil && (!showsBar || barFocus == .nextOffer)
    }

    /// An arrow of the remote.
    public enum Move: Hashable, Sendable {
        case left, right, up, down
    }
    /// A jump was just made over the bare picture: how far, for the
    /// side of the picture to say for a moment ("+10 s"). Nil while the
    /// bar is up, whose line and clock say it.
    public var jump: JumpMark?
    /// Where the line's knob is while it is not where the play is.
    public struct LineAim: Equatable, Sendable {
        public let position: Double
        public let isForward: Bool

        public init(position: Double, isForward: Bool) {
            self.position = position
            self.isForward = isForward
        }
    }

    /// While left or right is held down on the line: where its knob has
    /// run to. The line and the bar's clock show this, and the picture
    /// goes there at the release. Nil: the line shows where the play is.
    public var aim: LineAim?
    /// And the file's picture at that place, small, for over the knob:
    /// the scene the hold has got to. Nil where there is none to be
    /// had (that part of the file is not on this Apple TV yet): the
    /// clock alone says where the knob is then.
    public var scene: ScenePicture?
    /// A place on the line that a pointer is over, with the file's
    /// picture there.
    public struct Pointed: Equatable, Sendable {
        public let position: Double
        /// The scene at that place; nil where there is none to be had.
        public let scene: ScenePicture?

        public init(position: Double, scene: ScenePicture?) {
            self.position = position
            self.scene = scene
        }

        /// "16:22"
        public var positionText: String { ClockText.of(position) }
    }

    /// Where a pointer is over the line, while it only points: what
    /// stands over the line there (the scene, and its time). The knob
    /// stays where the play is. Once the pointer holds the knob, the
    /// knob goes with it, and `aim` and `scene` say where, as under a
    /// held arrow. Nil on a device with no pointer.
    public var pointed: Pointed?
    /// What the centre of the remote goes past now, as its button says
    /// it ("Skip intro", "Skip recap"): while the file's intro or its
    /// recap plays, where the file's own chapters or the server say
    /// that is. Nil: nothing to skip here.
    public var skip: String?
    /// An intro was just gone past with no press, for a profile that
    /// asked for that: what the corner says of it for a moment ("Intro
    /// skipped"). Words, not a button.
    public var skipped: String?
    public var position = 0.0
    public var duration = 0.0
    /// How much of the file is local, 0 to 1, for the bar's line; nil
    /// for a file that is here a part at a time.
    public var localFraction: Double?
    public var stalls = 0
    public var stallSeconds = 0.0

    public init(heading: String, title: Title? = nil, episode: Episode? = nil) {
        self.heading = heading
        self.title = title
        self.episode = episode
    }

    /// "S10 · E1 · The One After Joey and Rachel Kiss"; nil for a film.
    public var episodeLine: String? {
        guard let episode else { return nil }
        return [episode.place, episode.name].compactMap { $0 }.joined(separator: " · ")
    }

    /// "19 min left"; nil until the file's length is known.
    public var leftText: String? { leftText(in: Phrasebook.english.player) }

    public func leftText(in player: any PlayerPhrases) -> String? {
        duration > 0 ? ClockText.left(max(0, duration - linePosition), in: player) : nil
    }

    /// The place the bar's line and its clock show: where the play is,
    /// or, while an arrow is held on the line, where its knob has run to.
    public var linePosition: Double { aim?.position ?? position }

    // MARK: its numbers in words

    public var positionText: String { ClockText.of(linePosition) }
    public var durationText: String { ClockText.of(duration) }

    /// How far along the file the line's knob is, 0 to 1.
    public var playedFraction: Double {
        duration > 0 ? min(1, max(0, linePosition / duration)) : 0
    }

}
