import Domain
import Foundation
import Observation
import Phrasebook

/// One play, from the row's choice to the screen's closing: the start
/// gate, the stall count, what the screen says, where to resume.
///
/// The engine reports facts with the moment each happened; this model
/// decides what they mean and gives the engine its orders. It
/// knows no player library and no URL.
@MainActor
@Observable
public final class PlayerModel {
    public private(set) var screen: PlayerScreen
    /// The file has played to its end and nothing follows it: the screen
    /// may close itself.
    public private(set) var isOver = false
    /// The next episode is to take this one's place: by the countdown at
    /// the end of the file, or by a press there.
    public private(set) var handOver: PlayIntent?
    /// Nothing of the file reached this Apple TV in its first minute, or
    /// the server said before that it has nothing to send: not one
    /// byte, so no picture. The play goes on waiting and its
    /// screen says so; where the app took this version itself, the page
    /// that owns the play finds another (`LaunchModel.tryAnother`).
    public private(set) var didNotStart = false

    /// The row in it is the file's newest: listed again, it has another
    /// address.
    private var request: PlaybackRequest
    private let engine: any PlaybackEngine
    /// What the screen says; the log is English whatever this is.
    private let phrases: Phrasebook
    private let host: any PlaybackHost
    private let display: any DisplayMatching
    /// What the titles' files were found to be at earlier plays; nil:
    /// nothing is remembered, and the set is never asked ahead.
    private let pictures: (any PictureMemory)?
    /// What the set was asked for at the press, ahead of the file; nil:
    /// nothing was.
    @ObservationIgnored private var askedAhead: DisplayRequest?
    private let history: any WatchHistory
    private let choices: any TrackChoices
    private let looks: any SubtitleLookStore
    /// Where the sound's level is kept; nil on a device whose own
    /// remote has the sound: this model then has no notion of it.
    private let sounds: (any SoundStore)?
    private var sound: Sound?
    private let catalogue: any Catalogue
    /// What follows an episode, as the server says it; nil where the
    /// server says none of it at all, and the catalogue's order is read.
    private let whatFollows: NextTogether?
    private let source: any StreamSource
    private let tap: any PlaybackTap
    private let skips: any SkipSource
    private let log: any EventLog
    private let now: @MainActor () -> Date

    @ObservationIgnored private var counter = StallCounter()
    @ObservationIgnored private var gate = StartGate()
    /// The sitting this play is part of, kept between plays: after a
    /// long one that nobody touched, the end of an episode asks whether
    /// anybody is still watching instead of going on.
    @ObservationIgnored private let sitting: SittingKeeper
    /// That question is on the screen: which of its buttons has the
    /// focus. Nil: nothing is asked.
    @ObservationIgnored private var asking: PlayerScreen.StillWatching.Answer?
    /// The log was told that the next episode will not start by itself.
    @ObservationIgnored private var saidItWaits = false
    /// What the file's picture is, once the engine has said.
    @ObservationIgnored private var video: VideoFormat?
    /// The TV set was asked to follow the file and has not answered: it
    /// may be dark, and the start gate stays shut until it has.
    @ObservationIgnored private var displaySettles = false
    /// The set was asked for something in this play: it is given back
    /// when the play is over.
    @ObservationIgnored private var displayAsked = false
    /// The asking itself, until the set has answered.
    @ObservationIgnored private(set) var following: Task<Void, Never>?
    /// What came of the asking, for the summary.
    @ObservationIgnored private var displaySaid: String?
    @ObservationIgnored private var estimate = StartEstimate()
    @ObservationIgnored private var began: Date?
    @ObservationIgnored private var closed = false
    @ObservationIgnored private var resumedAt: Double?
    @ObservationIgnored private var firstFrameAfter: TimeInterval?
    @ObservationIgnored private var playingAfter: TimeInterval?
    @ObservationIgnored private var aheadAtStart: Double?
    @ObservationIgnored private var duration = 0.0
    @ObservationIgnored private var sample: EngineSample?
    @ObservationIgnored private var samples = 0
    @ObservationIgnored private var maxAhead = 0.0
    @ObservationIgnored private var readBlocked = false
    @ObservationIgnored private var waitingOn: String?
    @ObservationIgnored private var starved = false
    /// The engine's pause switch, once the gate is open: the user's pause.
    @ObservationIgnored private var pausedByUser = false
    /// Pressed while the gate held the picture: kept for when it opens.
    @ObservationIgnored private var userWantsPause = false
    /// The pause somebody asked for, by the remote or the system: the
    /// engine's own switch also goes on when it stops at an end.
    @ObservationIgnored private var askedPause = false
    /// The app is in the background: nobody sees this play.
    @ObservationIgnored private var away = false
    /// What was done to this play because the app went, not by
    /// anybody; nil once the app is in front again.
    @ObservationIgnored private var leaving: LeavingTheApp?
    /// The app has been in the background since the engine last made
    /// its picture's decoder: it is told so once the app is active.
    @ObservationIgnored private var pictureIsStale = false
    /// The player ended the stream short of the file's end and the file
    /// was opened again there: since when, where, and whether the
    /// player has shown its first frame there. Nil once the picture
    /// moves again.
    @ObservationIgnored private var reopening: (since: Date, at: Double, landed: Bool)?
    /// When that was done, lately.
    @ObservationIgnored private var reopenedAt: [Date] = []
    @ObservationIgnored private var atEnd = false
    /// The end of the file was told by the player's own pause there
    /// and by no word of it (`pausedItselfAtTheEnd`): where the play
    /// stood then. The player that never said the end will not say it
    /// is over either, so a position back from here is what says so.
    /// Nil once the player has named the end itself.
    @ObservationIgnored private var endToldByPauseAt: Double?
    @ObservationIgnored private var failure: String?
    /// The server being asked for the file's new address, after it said
    /// that the one it had is over.
    @ObservationIgnored private(set) var listingAgain: Task<Void, Never>?
    /// How much of the file was here when it was last asked for that: a
    /// new address that brings nothing and is over as well is not
    /// followed by a third.
    @ObservationIgnored private var listedAgainWith: Int64?
    @ObservationIgnored private var lastToggle: Date?
    /// The server being told that the file plays: once per play.
    @ObservationIgnored private(set) var telling: Task<Void, Never>?
    /// The catalogue being asked what follows: once per play.
    @ObservationIgnored private(set) var lookingAhead: Task<Void, Never>?
    @ObservationIgnored private var next: PlayIntent?
    /// For a film: the collection `next` is the next film of. A film
    /// that follows a film is suggested, in the credits'
    /// corner and at the end of the file, and waits for a press there:
    /// nothing of it starts by itself, and nothing is fetched for it.
    @ObservationIgnored private var nextCollection: String?
    /// What a film leads to; nil where nothing is suggested at a film's end.
    @ObservationIgnored private let related: (any RelatedSource)?
    /// Told what this play does, for the service the history is shared
    /// with; nil where there is none. Nothing here waits
    /// for it.
    @ObservationIgnored private let elsewhere: (any PlayTelling)?
    /// What follows is a film, not an episode.
    private var nextIsAFilm: Bool { next.map { $0.episode == nil } ?? false }
    /// The server being asked for the next episode's versions, so that
    /// one can be kept ready on the device: once per play.
    @ObservationIgnored private(set) var preparing: Task<Void, Never>?
    /// The engine was told to keep the next episode's file ready.
    @ObservationIgnored private var keepsNextReady = false
    /// Since when.
    @ObservationIgnored private var keptSince: Date?
    /// And then to remove it: why, for the summary. On leaving in the
    /// middle; at a hand-over, when nothing of it had arrived.
    @ObservationIgnored private var nextNotKept: String?
    /// How much of this play's own file stays on the device, once the
    /// play was left with it kept: "whole (1731 MiB)".
    @ObservationIgnored private var fileKept: String?
    /// Seconds until the next episode starts by itself, at the end.
    @ObservationIgnored private var countdown: Int?
    /// Seconds until it starts by itself while the credits play; nil
    /// outside them, and once somebody chose to watch them.
    @ObservationIgnored private var creditsCountdown: Int?
    /// Menu was pressed while the credits counted down: they are
    /// watched, and the next episode waits for a press or for the end.
    @ObservationIgnored private var watchesCredits = false
    /// The file's audio and subtitle tracks, and what is kept of a choice.
    @ObservationIgnored private var selection: TrackSelection
    @ObservationIgnored private var tracksOpen = false
    /// The column of the panel the focus starts in.
    @ObservationIgnored private var tracksFocus = MediaTrack.Kind.subtitles
    /// How the subtitles are drawn: as it was kept, then as the panel changed it.
    @ObservationIgnored private var look: SubtitleLook
    /// A press put the bar up until then.
    @ObservationIgnored private var barUntil: Date?
    /// Where the focus starts in the bar, by the press that brought it up.
    @ObservationIgnored private var barFocus = PlayerScreen.BarFocus.control(.playPause)
    /// The engine was told to lift the subtitles clear of the bar.
    @ObservationIgnored private var lifted = false
    /// The file's intro and its recap, where anybody says where they
    /// are: the file's own chapters, then the server.
    @ObservationIgnored private var plan = SkipPlan()
    /// The part whose offer is on the screen; nil: none is.
    @ObservationIgnored private var offered: Skippable?
    /// The picture is on its way past this part: by a press of its
    /// offer, or by itself.
    @ObservationIgnored private var skippingPast: Skippable?
    /// Whether this profile's intros are gone past with no press, and
    /// whether that happened in this play.
    @ObservationIgnored private var byItself: SkipsByItself
    /// The corner says "Intro skipped" until then.
    @ObservationIgnored private var skippedUntil: Date?
    /// It happened in this play, for the summary.
    @ObservationIgnored private var skippedByItself = false
    /// The server being asked where this file's intro and recap are:
    /// the asking that runs, or the last one.
    @ObservationIgnored private(set) var askingSkips: Task<Void, Never>?
    @ObservationIgnored private var skipAskRuns = false
    @ObservationIgnored private var skipAsks = 0
    @ObservationIgnored private var lastSkipAsk: Date?
    /// The server is not asked again in this play.
    @ObservationIgnored private var skipAsksAreOver = false
    /// False once the server said it has no such answer at all (not a
    /// file of its own, or a server without the route).
    @ObservationIgnored private var serverAnswersSkips = true
    @ObservationIgnored private var saidSkipsNotAsked = false
    /// The file's own chapters, as the engine listed them.
    @ObservationIgnored private var chapters: [Chapter] = []
    /// Where the file's credits begin, and whose word that is: the
    /// file's own chapters, then what the server read off the picture
    /// of its ending.
    @ObservationIgnored private var creditsPlan = CreditsPlan()
    /// The server's last answer said it has still to read the file's
    /// ending: it is asked again for the credits. Nil until it answered.
    @ObservationIgnored private var serverReadsTheEnding: Bool?
    /// The server is not asked again for the credits in this play.
    @ObservationIgnored private var creditsAsksAreOver = false
    @ObservationIgnored private var creditsAsks = 0
    /// A jump forward by the remote landed in the last part of a file
    /// that names no credits: somebody skipped to the end, and the next
    /// episode is offered from there as it is from named credits.
    /// A jump back takes it away again.
    @ObservationIgnored private var jumpedToTheEnd = false
    /// A jump over the bare picture: what the side of the picture says
    /// of it, until `jumpUntil`.
    @ObservationIgnored private var jump: JumpMark?
    @ObservationIgnored private var jumpUntil: Date?
    /// Left or right is held down on the bar's line, since `heldSince`.
    @ObservationIgnored private var held: LineHold?
    @ObservationIgnored private var heldSince: Date?
    /// The picture over the knob while that is so, and what was asked
    /// and shown of them in this hold.
    @ObservationIgnored private var scenes = HeldScenes()
    /// The asking that has not answered yet: one at a time, the newest
    /// place next.
    @ObservationIgnored private(set) var picturing: Task<Void, Never>?
    /// How many places had their picture over the knob in this play,
    /// and how many had none, for the summary.
    /// Where a pointer is on the line, and whether it holds the knob.
    @ObservationIgnored private var pointed: (place: Double, holdsTheKnob: Bool)?
    /// The scenes it was shown there, and the asking that is out for one.
    @ObservationIgnored private var pointedScenes = HeldScenes()
    @ObservationIgnored private(set) var pointing: Task<Void, Never>?
    @ObservationIgnored private var scenesShown = 0
    @ObservationIgnored private var scenesMissing = 0

    /// One press must not toggle twice, should the system deliver it both
    /// as a press and as a command.
    static let samePress: TimeInterval = 0.3
    /// A line of numbers in the log this often, in samples (seconds).
    static let logEvery = 10
    /// At the end of an episode the next one starts after this long,
    /// unless Menu is pressed first.
    static let nextStartsAfter = 5
    /// And this long after the file's credits begin, where the file
    /// says where they do, unless Menu is pressed first. It was 10
    /// for one run on an Apple TV, which was too long.
    static let nextStartsInCreditsAfter = 5
    /// A position this far back from where the player paused itself at
    /// the file's end is a play that left the end (`endToldByPauseAt`):
    /// more than its last picture's own place can differ by.
    static let backFromTheEnd = 1.0
    /// How long the bar stays over the picture after a press.
    static let barStays: TimeInterval = 5
    /// One press of left or right: this far back or forward.
    public static let step = 10.0
    /// A stream the player ended short of its file's end is opened
    /// again where it stopped, by itself, this many times
    static let reopens = 2
    /// within so long: a file that is sound plays on, and one that is
    /// broken at that place ends there again at once.
    static let reopensWithin: TimeInterval = 60
    /// A file opened again has its picture moving within so long, or
    /// the play is over.
    static let reopenedWithin: TimeInterval = 30
    /// An arrow that has been down this long is held, not pressed. The
    /// number is here for whatever hears the remote to take.
    public static let holdBegins: TimeInterval = 0.5
    /// A version is given this long to deliver its first byte: to this
    /// play, and to the file kept ready for the next one. A start on a
    /// slow link has bytes long before; one that has none by then is
    /// waiting on a server that does not have the file to send.
    public static let startsWithin: TimeInterval = 60
    /// A start that has taken this long has taken longer than one does
    /// (3 to 8 s on a home link), and the screen says so.
    static let longStart: TimeInterval = 12
    /// While the server is still working on an episode's file it is
    /// asked again this often where its intro is,
    static let asksSkipsEvery: TimeInterval = 20
    /// while the play is in the file's first minutes: an intro is not
    /// later than that,
    static let asksSkipsWithin = 600.0
    /// and so many times at most in a play, should it stand paused there.
    static let asksSkipsAtMost = 30
    /// While the server has still to read the ending of an episode's
    /// file (it waits for the whole file, then reads for about a
    /// minute), it is asked again this often where the credits begin,
    static let asksCreditsEvery: TimeInterval = 30
    /// not in the file's last seconds, where the answer would change
    /// nothing,
    static let asksCreditsBefore = 30.0
    /// and so many times at most in a play: an hour of asking, should
    /// the file never be whole there or the play stand paused.
    static let asksCreditsAtMost = 120
    /// How long the corner says "Intro skipped" after an intro was
    /// gone past by itself.
    static let skippedStays: TimeInterval = 4
    /// How long the side of the picture says "+10 s" after a jump over
    /// the bare picture: long enough to read, gone before it is in the way.
    static let markStays: TimeInterval = 1.5

    public init(request: PlaybackRequest, engine: any PlaybackEngine, host: any PlaybackHost,
                display: any DisplayMatching, pictures: (any PictureMemory)? = nil,
                history: any WatchHistory, choices: any TrackChoices, looks: any SubtitleLookStore,
                sounds: (any SoundStore)? = nil,
                reads: SubtitleLanguage = .standard, skipsIntrosByThemselves: Bool = false, catalogue: any Catalogue,
                source: any StreamSource, tap: any PlaybackTap, skips: any SkipSource,
                sitting: SittingKeeper? = nil, related: (any RelatedSource)? = nil, elsewhere: (any PlayTelling)? = nil,
                next: NextTogether? = nil,
                log: any EventLog, phrases: Phrasebook = .english,
                now: @escaping @MainActor () -> Date = { Date() }) {
        self.phrases = phrases
        whatFollows = next
        self.sitting = sitting ?? SittingKeeper()
        self.request = request
        self.engine = engine
        self.host = host
        self.display = display
        self.pictures = pictures
        self.history = history
        self.choices = choices
        self.looks = looks
        look = looks.look()
        self.sounds = sounds
        sound = sounds?.sound()
        self.catalogue = catalogue
        self.source = source
        self.tap = tap
        self.skips = skips
        self.related = related
        self.elsewhere = elsewhere
        byItself = SkipsByItself(isOn: skipsIntrosByThemselves)
        self.log = log
        self.now = now
        selection = TrackSelection(kept: choices.choice(for: request.playable.titleID), reads: reads)
        screen = PlayerScreen(heading: request.heading, title: request.title, episode: request.episode)
    }

    // MARK: the play's life

    /// Plays until the engine has stopped. Call once.
    public func run() async {
        guard let events = begin() else { return }
        for await event in events { handle(event) }
    }

    /// Starts the engine and the system's side of the play.
    func begin() -> AsyncStream<TimedEngineEvent>? {
        guard began == nil, !closed else { return nil }
        began = now()
        let row = request.row
        note("open \(request.heading): \([row.resolution, row.release, row.source].compactMap { $0 }.joined(separator: " · "))")
        if sitting.begins(request.playable, at: now()) { note("sitting: it goes on, \(sitting.words(at: now()))") }
        resumedAt = request.fromStart ? nil : history.entry(of: request.playable)?.resumePosition
        if let resumedAt {
            // Beginning in the middle is a seek, until 1 s has played.
            counter.seekBegan()
            note("resuming at \(Self.clock(resumedAt))")
        }
        if byItself.isOn { note("skip: this profile has intros skipped by themselves") }
        host.begin(title: request.heading) { [weak self] in self?.system($0) }
        host.update(holding: true, position: resumedAt ?? 0, duration: 0)
        refresh()
        engine.draw(subtitles: look)
        if let sound { engine.play(at: sound) }
        askAhead()
        return engine.start(request, at: resumedAt)
    }

    /// The TV set is asked at the press of Play, where an earlier play
    /// found what this title's files are: the same
    /// release again, or another episode of the series. The set is then
    /// dark while the file is being fetched anyway, and the film starts
    /// about when it would have without matching. The engine is told
    /// not to open the file until the set has answered: nothing is
    /// drawn while it switches. What the file says of itself still
    /// decides when it is read (`follow`).
    private func askAhead() {
        guard let remembered = pictures?.picture(of: request.playable.titleID),
              let ask = DisplayRequest(remembered: remembered, for: request),
              display.standing.permission == .allowed else { return }
        askedAhead = ask
        displaySettles = true
        displayAsked = true
        displaySaid = "TV asked for \(VideoWords.rate(ask.hertz)) Hz (no answer before the play was left)"
        note("display: \(DisplayWords.ahead(ask, of: remembered, episode: request.episode != nil))")
        engine.holdPicture()
        // The loading screen says it from the press.
        refresh()
        following = Task { [weak self, display, engine] in
            let answer = await display.match(ask)
            // Also for a play that was left meanwhile: an engine that
            // has stopped opens nothing.
            engine.openPicture()
            guard let self else { return }
            displaySettles = false
            said(display: DisplayWords.of(answer, to: ask), short: DisplayWords.short(answer, to: ask))
            refresh()
        }
    }

    /// The screen is going away. Safe to call twice.
    public func close() {
        guard !closed else { return }
        closed = true
        guard began != nil else { return }
        report(counter.finish(at: now()))
        if counter.playbackStarted, let kept = keepProgress() {
            // The play's last word elsewhere is this Apple TV's own
            // verdict: finished at its credits, or left where it stands.
            tellElsewhere(kept.watched ? .finished : .left)
        }
        lookingAhead?.cancel()
        preparing?.cancel()
        askingSkips?.cancel()
        listingAgain?.cancel()
        if keepsNextReady, !leavesAtTheEnd {
            // Left in the middle: what comes next is this file again, not
            // the one after it. Nothing is fetched for nobody.
            note("next: left before the end, what was kept ready is removed")
            nextNotKept = "left before the end"
            engine.keepReady(nil)
        }
        let keepsFile = keepsItsFile
        if keepsFile, let sample {
            // What comes next is this file again (before this, every
            // play taken up again fetched its file anew, a film's 8.4
            // GB among them, though it was whole on the Apple TV).
            fileKept = Self.words(EngineSample.Kept(localBytes: sample.localBytes, sizeBytes: sample.sizeBytes,
                                                    complete: sample.complete))
            note("left before the end: this file stays on this device, for when it is taken up again (\(fileKept ?? ""))")
        }
        engine.stop(keepingFile: keepsFile)
        host.end()
        // After the engine was told to stop: nothing is drawn while the
        // set switches back.
        if displayAsked { display.release(anotherFollows: handOver != nil) }
        note("summary: \(summary)")
    }

    /// Whether the play's own file is worth keeping when the screen
    /// goes: it is left where this file is what comes next (not at its
    /// end, not for the next episode), it did not fail, and something
    /// of it is on this Apple TV.
    private var keepsItsFile: Bool {
        guard !leavesAtTheEnd, failure == nil else { return false }
        return (sample?.localBytes ?? 0) > 0
    }

    // MARK: the remote

    public func togglePause() {
        touched()
        togglePause(source: "remote")
    }

    /// Any press of the remote in the player: the sitting's count of
    /// episodes that nobody touched begins again.
    private func touched() {
        sitting.pressed(at: now())
    }

    /// An arrow of the remote. Over the bare picture, left and right go
    /// 10 s back and forward and no bar comes up over it, only a small
    /// "+10 s" at the side for a moment; up and down bring the bar up.
    /// In the bar: on the line, left and right jump too and down
    /// reaches the buttons; among the buttons, left and right move
    /// along them and up goes back to the line.
    ///
    /// While the corner offers the next episode, the offer is where
    /// up leads. Over the bare picture it has the focus
    /// already, and up leaves it there, where it used to bring the bar
    /// up and take the focus away from it; in the bar, up from the
    /// line reaches it, and down goes back to the line.
    ///
    /// The focus in the bar is this model's, not the system's: the
    /// system's own would wander from the last button up to the line.
    public func move(_ direction: PlayerScreen.Move) {
        guard began != nil, !closed, failure == nil else { return }
        touched()
        // The question's two buttons stand side by side.
        if asking != nil {
            if direction == .left { asking = .goOn }
            if direction == .right { asking = .stop }
            refresh()
            return
        }
        guard screen.showsBar else {
            switch direction {
            case .left: seek(by: -Self.step)
            case .right: seek(by: Self.step)
            case .up where offersNextInTheCorner:
                note("remote: up, to the next episode's offer, which has the focus")
            case .up, .down: showControls()
            }
            return
        }
        barUntil = now().addingTimeInterval(Self.barStays)
        // While an arrow is held the line is the hold's: should the
        // system say the same arrow again meanwhile, it is not a press.
        if held != nil, direction == .left || direction == .right { return }
        switch (barFocus, direction) {
        case (.line, .left): seek(by: -Self.step)
        case (.line, .right): seek(by: Self.step)
        case (.line, .down): barFocus = .control(screen.controls.first ?? .playPause)
        case (.control, .up): barFocus = .line
        case (.line, .up) where offersNextInTheCorner:
            barFocus = .nextOffer
            note("remote: up from the line, to the next episode's offer")
        case (.nextOffer, .down): barFocus = .line
        case (.control(let control), .left), (.control(let control), .right):
            let row = screen.controls
            if let index = row.firstIndex(of: control) {
                barFocus = .control(row[min(row.count - 1, max(0, index + (direction == .right ? 1 : -1)))])
            }
        case (.line, .up), (.control, .down), (.nextOffer, _):
            break
        }
        refresh()
    }

    /// The corner shows the next episode's offer over a picture: while
    /// the credits play, or after a jump to the end. Not the end's own
    /// card, and not while "Skip intro" has the corner.
    private var offersNextInTheCorner: Bool {
        screen.next != nil && screen.skip == nil && screen.phase.hasPicture && handOver == nil
    }

    /// A jump by so much. It brings no bar up: over the bare picture the
    /// picture is the answer, with a small mark at its side that says
    /// how far ("+10 s"). A bar that is up stays
    /// for its seconds more, its focus where it was, and its line and
    /// its clock say the jump: no mark then.
    public func seek(by seconds: Double) {
        guard began != nil, !closed, failure == nil, asking == nil else { return }
        touched()
        let from = counter.position
        counter.seekBegan()
        note(String(format: "seek %+.0f s from %@", seconds, Self.clock(from)))
        jumped(to: from + seconds, forward: seconds > 0)
        engine.seek(by: seconds)
        if screen.showsBar {
            barUntil = now().addingTimeInterval(Self.barStays)
        } else {
            mark(seconds, from: from)
        }
        refresh()
    }

    /// Left or right is held down, as the remote's own press of it was
    /// not let go. On the bar's line the knob and the clock run that
    /// way from here, faster the longer it is held (`LineHold`), and
    /// the bar stays. Over the bare picture the bar comes up for it,
    /// the focus on its line, and the knob runs there the same way:
    /// whoever looks for a place sees where the hold has got to. On a
    /// button of the bar a hold is what its press was, and nothing
    /// more.
    ///
    /// `onTheLine`: the arrows are the line's wherever the bar's focus
    /// is, as on a device whose bar is clicked and has no focus to
    /// move: a keyboard's arrow held down runs the knob from a bar that
    /// is up as from the bare picture.
    public func hold(_ direction: PlayerScreen.Move, onTheLine: Bool = false) {
        guard began != nil, !closed, failure == nil, duration > 0, held == nil, asking == nil,
              direction == .left || direction == .right else { return }
        touched()
        if screen.showsBar {
            if onTheLine, !tracksOpen { barFocus = .line }
            guard barFocus == .line else { return }
        } else {
            guard phase.hasPicture, !tracksOpen else { return }
            note("remote: \(direction == .right ? "right" : "left") held over the picture: the bar is up, on its line")
            barFocus = .line
        }
        held = LineHold(from: counter.position, isForward: direction == .right, duration: duration)
        heldSince = now()
        scenes = HeldScenes()
        barUntil = now().addingTimeInterval(Self.barStays)
        refresh()
        picture()
    }

    /// Asks the engine for the picture at the place the knob has run
    /// to: at the hold's beginning and with every pulse
    /// of it, one asking at a time, so that a knob that outruns the
    /// reading is given the newest place and not every place it passed.
    /// Only a held arrow asks: a press moves the real picture.
    private func picture() {
        guard picturing == nil, let held, let heldSince, !closed else { return }
        let place = held.target(after: now().timeIntervalSince(heldSince))
        guard scenes.asks(place) else { return }
        let asked = now()
        picturing = Task { [weak self, engine] in
            let picture = await engine.picture(near: place)
            guard let self else { return }
            picturing = nil
            // The hold may be over, or another one: this was that one's.
            guard self.held == held, self.heldSince == heldSince else { return }
            scenes.answered(picture, for: place, after: now().timeIntervalSince(asked))
            refresh()
        }
    }

    /// The arrow was let go: the picture goes where the knob ran to, in
    /// one jump, and the bar stays for its seconds more.
    public func release() {
        guard let held, let heldSince else { return }
        self.held = nil
        self.heldSince = nil
        scenesShown += scenes.shown
        scenesMissing += scenes.missing
        guard began != nil, !closed, failure == nil else { return }
        let seconds = now().timeIntervalSince(heldSince)
        let target = held.target(after: seconds)
        barUntil = now().addingTimeInterval(Self.barStays)
        // A hold that went nowhere (at the file's very beginning, or
        // already at its end) is no jump.
        if abs(target - held.from) >= 1 {
            counter.seekBegan()
            note(String(format: "seek: %@ held on the line for %.1f s, from %@ to %@", held.isForward ? "right" : "left",
                        seconds, Self.clock(held.from), Self.clock(target)) + scenes.words)
            jumped(to: target, forward: held.isForward)
            engine.seek(to: target)
        }
        refresh()
    }

    // MARK: a pointer on the line

    /// A pointer is over the line at that place of the file, in seconds,
    /// or has left it (nil). While it points, the scene at that place
    /// stands over the line, and the knob stays where the play is. A
    /// pointer that holds the knob keeps it wherever it goes, off the
    /// line too, until it lets go. While an arrow is held the line is
    /// the hold's.
    public func point(at place: Double?) {
        guard began != nil, !closed, failure == nil, duration > 0, held == nil, asking == nil else { return }
        guard let place else {
            if pointed?.holdsTheKnob != true { pointed = nil }
            refresh()
            return
        }
        pointed = (min(duration, max(0, place)), pointed?.holdsTheKnob ?? false)
        if screen.showsBar { barUntil = now().addingTimeInterval(Self.barStays) }
        refresh()
        pictureThePointed()
    }

    /// The pointer holds the line's knob, and has it at that place: the
    /// knob and the clock follow, with the scene there over the knob,
    /// and the picture plays on where it was until the knob is let go.
    public func drag(to place: Double) {
        guard began != nil, !closed, failure == nil, duration > 0, held == nil, asking == nil, phase.hasPicture, !tracksOpen else { return }
        touched()
        if pointed?.holdsTheKnob != true { putBarUp(focus: .line) }
        pointed = (min(duration, max(0, place)), true)
        barUntil = now().addingTimeInterval(Self.barStays)
        refresh()
        pictureThePointed()
    }

    /// The pointer let the knob go: the picture goes where the knob is,
    /// in one jump. A click on the line is a knob taken and let go in
    /// one place.
    public func drop() {
        guard let pointed, pointed.holdsTheKnob else { return }
        self.pointed = (pointed.place, false)
        scenesShown += pointedScenes.shown
        scenesMissing += pointedScenes.missing
        guard began != nil, !closed, failure == nil else { return }
        let from = counter.position
        barUntil = now().addingTimeInterval(Self.barStays)
        if abs(pointed.place - from) >= 1 {
            counter.seekBegan()
            note("seek: the line's knob let go at \(Self.clock(pointed.place)), from \(Self.clock(from))")
            jumped(to: pointed.place, forward: pointed.place > from)
            engine.seek(to: pointed.place)
        }
        refresh()
    }

    /// Asks the engine for the picture at the place the pointer is at:
    /// one asking at a time, so that a pointer that outruns the reading
    /// is given the newest place and not every place it passed.
    private func pictureThePointed() {
        guard pointing == nil, let place = pointed?.place, !closed, pointedScenes.asks(place) else { return }
        let asked = now()
        pointing = Task { [weak self, engine] in
            let picture = await engine.picture(near: place)
            guard let self else { return }
            pointing = nil
            guard pointed != nil else { return }
            pointedScenes.answered(picture, for: place, after: now().timeIntervalSince(asked))
            refresh()
            // The pointer went on meanwhile.
            pictureThePointed()
        }
    }

    /// The mark of a jump over the bare picture, for its moment. A
    /// press the same way while it is up adds to it.
    private func mark(_ seconds: Double, from position: Double) {
        let at = now()
        if let jump, let jumpUntil, at < jumpUntil {
            self.jump = jump.pressed(seconds, at: position, duration: duration)
        } else {
            jump = JumpMark(from: position, asked: seconds, duration: duration)
        }
        jumpUntil = at.addingTimeInterval(Self.markStays)
    }

    /// What a jump means for the next episode. Where it is being
    /// counted down to, the seconds begin again: somebody is looking
    /// for a place. And in a file that names no credits, a jump forward
    /// into its last part (where it counts as watched) is somebody
    /// skipping to the end: the next episode is offered from there, and
    /// starts by itself as it does in named credits. A jump back means
    /// the opposite.
    private func jumped(to target: Double, forward: Bool) {
        byItself.jumped(to: target, forward: forward)
        creditsCountdown = nil
        guard !creditsPlan.areNamed, duration > 0 else { return }
        let lands = forward && target >= ResumePoint.watchedFrom(duration: duration)
        if lands, !jumpedToTheEnd, next != nil {
            note("seek: into the last part of a file that names no credits; the next \(nextIsAFilm ? "film" : "episode") is offered from there")
        }
        jumpedToTheEnd = lands
    }

    /// The centre of the remote, pressed: past the intro or the recap,
    /// while it plays and the screen offers that. Anywhere else it does
    /// nothing.
    public func skipIntro() {
        guard began != nil, !closed, failure == nil, screen.skip != nil, let part = offered else { return }
        touched()
        skippingPast = part
        // From here on the intro is somebody's own to skip.
        if part.kind == .intro { byItself.pressed() }
        // A seek like any other: the wait after it is not a stall.
        counter.seekBegan()
        note("remote: skip \(part.name), from \(Self.clock(counter.position)) to \(Self.clock(part.end))")
        engine.seek(to: part.end)
        refresh()
    }

    /// For a profile that has intros gone past by themselves: this
    /// play has run into its intro (`SkipsByItself`), and the picture
    /// goes to where it ends, with a word in the corner for a moment.
    private func skipByItselfIfDue() {
        guard began != nil, !closed, failure == nil, skippingPast == nil, counter.playbackStarted, !atEnd else { return }
        let runs = phase == .playing && !tracksOpen && held == nil && !away
        switch byItself.verdict(for: plan.intro, at: counter.position, resumedAt: resumedAt, runs: runs) {
        case .skip:
            guard let intro = plan.intro else { return }
            skippingPast = intro
            skippedByItself = true
            skippedUntil = now().addingTimeInterval(Self.skippedStays)
            counter.seekBegan()
            note("skip: the intro is skipped by itself, from \(Self.clock(counter.position)) to \(Self.clock(intro.end)) (its times: \(intro.origin.words))")
            engine.seek(to: intro.end)
        case .leave(let why):
            note("skip: the intro is not skipped by itself in this play (\(why)): it is the button's")
        case nil:
            break
        }
    }

    // MARK: what the server knows of the intro

    /// Asks the server where this file's intro and recap are: once the
    /// picture moves, for an episode. The play does not wait for it.
    /// The file's own chapters win whatever it says (`SkipPlan`), and
    /// it is asked all the same: it may know a recap the file does not
    /// name.
    private func askWhatCanBeSkipped() {
        guard !skipAsksAreOver, !skipAskRuns, !closed, failure == nil else { return }
        guard case .episode = request.playable else {
            skipAsksAreOver = true
            creditsAsksAreOver = true
            return
        }
        askTheServer()
    }

    /// One asking: what it answers is the intro's, the recap's and the
    /// credits' alike, whichever of them it was asked for.
    private func askTheServer() {
        skipAsks += 1
        lastSkipAsk = now()
        skipAskRuns = true
        let asking = skipAsks
        askingSkips = Task { [skips, request, weak self] in
            do {
                let times = try await skips.times(for: request)
                guard !Task.isCancelled, let self, !self.closed else { return }
                self.skipAskRuns = false
                self.told(times, asking: asking)
            } catch let failure as Failure {
                self?.skipsNotAsked(failure.message)
            } catch {
                // The play went away.
                self?.skipAskRuns = false
            }
        }
    }

    /// While the server is still working on the file, in its first
    /// minutes, and nothing surer than the crowd's word is known of
    /// its intro: asked again, now and then.
    private func askAgainWhatCanBeSkipped() {
        guard !skipAsksAreOver, !skipAskRuns, let last = lastSkipAsk, now().timeIntervalSince(last) >= Self.asksSkipsEvery else { return }
        guard counter.position < Self.asksSkipsWithin, skipAsks < Self.asksSkipsAtMost, plan.introCouldBeSurer else {
            skipAsksAreOver = true
            note("skip: the server is not asked again in this play (\(plan.introCouldBeSurer ? "past where an intro is looked for" : "the intro is known"))")
            return
        }
        askWhatCanBeSkipped()
    }

    /// While the server has still to read the file's ending, and
    /// nobody has said where the credits begin: asked again, now and
    /// then, for as long as the answer could still matter. The intro's
    /// own asking has its own rules (above); an answer to either is an
    /// answer to both.
    private func askAgainWhereTheCreditsAre() {
        guard !creditsAsksAreOver, serverReadsTheEnding == true, !skipAskRuns, !closed, failure == nil else { return }
        guard creditsPlan.mark == nil else {
            // The file's own chapters said it meanwhile.
            creditsAsksAreOver = true
            return
        }
        guard let last = lastSkipAsk, now().timeIntervalSince(last) >= Self.asksCreditsEvery else { return }
        guard duration <= 0 || counter.position < duration - Self.asksCreditsBefore else { return }
        guard creditsAsks < Self.asksCreditsAtMost else {
            creditsAsksAreOver = true
            note("credits: the server is not asked again for them in this play (asked \(creditsAsks) times while it had still to read the file's ending)")
            return
        }
        creditsAsks += 1
        askTheServer()
    }

    /// The next episode is being fetched from the server: there it is
    /// another episode of the season to compare this one's sound with
    /// (the server compares only what was played). Where nothing surer
    /// than the crowd's word is known of this one's intro, and the
    /// play is still where an intro is looked for, the asking begins
    /// again, after its usual wait. Without it, the first
    /// episode played of a season had its intro known on the server
    /// 28 s after the app had last asked.
    private func askAgainNowTheServerHasAnotherEpisode() {
        guard skipAsksAreOver, serverAnswersSkips, !closed, failure == nil, case .episode = request.playable,
              plan.introCouldBeSurer, counter.position < Self.asksSkipsWithin, skipAsks < Self.asksSkipsAtMost else { return }
        skipAsksAreOver = false
        lastSkipAsk = now()
        note("skip: the next episode is being fetched, which gives the server another to compare this one with: it is asked again")
    }

    private func told(_ times: SkipTimes?, asking: Int) {
        guard let times else {
            serverAnswersSkips = false
            skipAsksAreOver = true
            creditsAsksAreOver = true
            serverReadsTheEnding = nil
            note("skip: the server has nothing to say of this file's intro (not a file of its own, or a server that does not answer this); not asked again")
            return
        }
        let words: (String, SkipTimes.Part?) -> String = { name, part in
            part.map {
                "the \(name) \(Self.clock($0.start)) to \(Self.clock($0.end)) by \($0.by.rawValue)"
                    + ($0.by == .sound ? " (\($0.agreed) other episode(s) agree)" : "")
            } ?? "no \(name)"
        }
        let credits = times.credits.map { "the credits from \(Self.clock($0.start)) by \($0.by.rawValue)" } ?? "no credits"
        let more: String
        switch (times.settled, times.creditsSettled) {
        case (true, true): more = "that is all it will know"
        case (false, true): more = "it is still working on this file"
        case (true, false): more = "it has still to read the file's ending"
        case (false, false): more = "it is still working on this file, and has still to read its ending"
        }
        note("skip: the server says (asking \(asking)): \(words("intro", times.intro)), \(words("recap", times.recap)), \(credits); \(more)")
        let before = plan
        for part in plan.told(times, shown: offered?.kind) {
            note("skip: the \(part.name) is \(Self.clock(part.start)) to \(Self.clock(part.end)), from \(part.origin.words)")
        }
        for (told, known) in [(Skippable(.intro, times.intro), before.intro), (Skippable(.recap, times.recap), before.recap)] {
            guard let told, let known, told != known, plan.intro != told, plan.recap != told else { continue }
            note("skip: the \(told.name) stays as it was known, from \(known.origin.words)"
                + (offered?.kind == told.kind ? ": its offer is on the screen" : ""))
        }
        if times.settled { skipAsksAreOver = true }
        told(times.credits, settled: times.creditsSettled)
        skipByItselfIfDue()
        refresh()
    }

    /// What the server said of the credits. The file's own chapters
    /// win whatever it says, and an offer on the screen is not changed
    /// under it (`CreditsPlan`).
    private func told(_ credits: SkipTimes.Credits?, settled: Bool) {
        let wasReading = serverReadsTheEnding == true
        serverReadsTheEnding = !settled
        creditsPlan.told(credits)
        findCredits()
        guard settled, !creditsAsksAreOver else { return }
        creditsAsksAreOver = true
        if wasReading, credits == nil, creditsPlan.mark == nil {
            note("credits: the server has read the file's ending and found none; it is not asked again for them in this play")
        }
    }

    /// The asking failed: a line in the log, once a play, and the play
    /// as it is. It is asked again as if the server were still working.
    private func skipsNotAsked(_ why: String) {
        skipAskRuns = false
        guard !closed, !saidSkipsNotAsked else { return }
        saidSkipsNotAsked = true
        note("skip: the server could not be asked where the intro is: \(why)")
    }

    /// The centre of the remote, pressed. In the bar: the button under
    /// the focus, and on the line play/pause. Over the bare picture:
    /// what the corner of the screen offers there (past the intro while
    /// "Skip intro" is up; the next episode at once while it is
    /// offered, and at the end of the file), and with nothing offered
    /// it brings the bar up, with its buttons: nothing the remote does
    /// is hidden.
    public func select() {
        touched()
        if let asking {
            answer(asking)
            return
        }
        if screen.showsBar {
            switch barFocus {
            case .line: press(.playPause)
            case .control(let control): press(control)
            case .nextOffer:
                guard offersNextInTheCorner else { return }
                note("remote: next episode, from its offer over the bar, \(offerPlace.inside) at \(Self.clock(counter.position))")
                playNext()
                refresh()
            }
        } else if screen.skip != nil {
            skipIntro()
        } else if screen.next != nil, handOver == nil {
            if !atEnd { note("remote: next episode, from \(offerPlace.from) at \(Self.clock(counter.position))") }
            playNext()
            refresh()
        } else {
            showControls()
        }
    }

    /// The bar, with its line and its buttons, the focus on play/pause:
    /// what the centre, up and down do over the bare picture.
    public func showControls() {
        touched()
        guard began != nil, !closed, failure == nil, phase.hasPicture, !tracksOpen else { return }
        if !screen.showsBar { note("remote: the bar is up") }
        putBarUp(focus: .control(.playPause))
        refresh()
    }

    /// The bar taken off a picture that plays, and nothing else: what a
    /// tap on the picture does where the screen is touched and the bar
    /// is up. A pause keeps its bar, and the next episode's seconds go
    /// on counting: this lets no credits play, as Menu does.
    public func hideControls() {
        guard began != nil, !closed, screen.showsBar, phase != .paused, !tracksOpen else { return }
        touched()
        note("remote: the bar is taken away")
        barUntil = nil
        refresh()
    }

    /// A button of the bar, pressed.
    public func press(_ control: PlayerScreen.Control) {
        guard began != nil, !closed, failure == nil else { return }
        touched()
        switch control {
        case .playPause:
            togglePause()
        case .skipIntro, .skipRecap:
            skipIntro()
            putBarUp(focus: .control(.playPause))
        case .nextEpisode:
            guard next != nil, handOver == nil else { return }
            note("remote: next episode, from the bar at \(Self.clock(counter.position))")
            if !leavesAtTheEnd { note("next: this episode counts as watched: somebody went on from it") }
            playNext()
        case .subtitles:
            openTracks(on: .subtitles)
        case .audio:
            openTracks(on: .audio)
        }
        refresh()
    }

    /// Menu, pressed. It closes the panel, back to the bar; else, while
    /// the next episode counts down, it lets the credits play; else it
    /// takes the bar off a picture that plays. Each uses the press up
    /// (true). Anything else is not this model's (false): Menu leaves,
    /// as it does from a pause.
    public func menu() -> Bool {
        guard !closed else { return false }
        touched()
        if asking != nil { note(nextIsAFilm ? "remote: Menu at the next film's card" : "remote: Menu at the question: the sitting ends here") }
        if tracksOpen {
            closeTracks()
            return true
        }
        if watchCredits() { return true }
        if screen.showsBar, phase != .paused {
            barUntil = nil
            refresh()
            return true
        }
        return false
    }

    /// The next episode now, without waiting for the countdown.
    ///
    /// It carries the version that was kept ready for it, and the server
    /// is not asked again; unless nothing of that version reached this
    /// Apple TV in the time a version is given (a list the server
    /// made while what it asks did not answer once had a release that
    /// never came). Then the version is dropped, and the next episode
    /// asks the server as a press of Play does.
    public func playNext() {
        touched()
        goOn(byItself: false)
    }

    /// The next episode, with or without somebody's press. One that
    /// starts by itself is one more of the sitting that nobody touched.
    private func goOn(byItself: Bool) {
        guard let next, !closed, handOver == nil else { return }
        if byItself { sitting.goesOnByItself(to: next.playable) }
        asking = nil
        note("next: \(next.heading) takes over")
        guard next.rowWasPrepared, keptGotNothing else {
            handOver = next
            return
        }
        note("next: nothing of the version kept ready for it reached this device in \(Int(Self.startsWithin)) s and more: "
            + "it is dropped, and the server is asked again")
        nextNotKept = "nothing of it had arrived"
        engine.keepReady(nil)
        handOver = next.unprepared()
    }

    /// The file kept ready has had its time and has nothing to show.
    /// One that the shelf removed (it did not fit, its download failed)
    /// has nothing either.
    private var keptGotNothing: Bool {
        guard keepsNextReady, let keptSince, now().timeIntervalSince(keptSince) >= Self.startsWithin else { return false }
        return (sample?.kept?.localBytes ?? 0) == 0
    }

    /// Menu, pressed: while the credits count down to the next episode
    /// it means "let them play", and the press is used up (true). The
    /// next episode then waits for the centre, or for the end of the
    /// file. Anywhere else Menu is not this model's (false).
    public func watchCredits() -> Bool {
        guard !closed, creditsCountdown != nil, inCredits else { return false }
        watchesCredits = true
        creditsCountdown = nil
        note("remote: Menu at \(Self.clock(counter.position)): \(creditsPlan.areNamed ? "the credits play" : "the rest plays") on, the next episode waits for a press")
        refresh()
        return true
    }

    // MARK: the sound and the subtitles

    /// The panel where they are chosen. Nothing happens before the file
    /// is loaded, at its end, or once the play has failed.
    ///
    /// `kind`: the column the focus starts in, by the button that opened
    /// it. The bar goes while the panel is up.
    public func openTracks(on kind: MediaTrack.Kind = .subtitles) {
        guard began != nil, !closed, failure == nil, !atEnd, selection.tracks != nil, !tracksOpen else { return }
        touched()
        tracksOpen = true
        tracksFocus = kind
        // Where the bar's focus is when the panel is closed again.
        barFocus = .control(kind == .audio ? .audio : .subtitles)
        note("remote: sound and subtitles opened")
        refresh()
    }

    /// Menu in the panel: back to the bar, on the button it came from.
    public func closeTracks() {
        guard tracksOpen else { return }
        touched()
        tracksOpen = false
        barUntil = now().addingTimeInterval(Self.barStays)
        refresh()
    }

    /// Nil: none of them.
    public func chooseSubtitles(_ track: Int?) {
        touched()
        choose(.subtitles, track)
    }

    public func chooseAudio(_ track: Int) {
        touched()
        choose(.audio, track)
    }

    /// The engine gets its order, the choice is kept for the film or the
    /// series, and the panel goes: the picture is the answer.
    private func choose(_ kind: MediaTrack.Kind, _ track: Int?) {
        guard began != nil, !closed, failure == nil, let order = selection.chose(kind, track: track) else { return }
        note("remote: \(TrackWords.order(kind, track: track.flatMap { selection.track(kind, $0) })), kept for \(request.playable.titleID)")
        // The engine reads the file again from a little before the
        // position: a wait for that is a track wait, not a stall.
        counter.trackSwitched()
        engine.select(order.kind, track: order.track)
        choices.keep(selection.choice, for: request.playable.titleID)
        tracksOpen = false
        // The bar goes too: the first line is to be read where it belongs.
        barUntil = nil
        refresh()
    }

    /// How the subtitles are drawn, from the panel: the engine gets its
    /// order and the look is kept for whoever is watching, for every
    /// title. The panel goes, like after any choice: under it the
    /// subtitles cannot be judged.
    public func drawSubtitles(_ look: SubtitleLook) {
        guard began != nil, !closed, failure == nil else { return }
        touched()
        if look != self.look {
            self.look = look
            looks.keep(look)
            note("remote: subtitles drawn \(TrackWords.look(look))")
            engine.draw(subtitles: look)
        }
        tracksOpen = false
        barUntil = nil
        refresh()
    }

    // MARK: how loud

    /// A key up or down, so many presses of it: the level moves by
    /// whole steps, and a silence ends. The bar comes for its seconds:
    /// its slider is what says the level.
    public func changeSound(by steps: Int) {
        guard let sound, steps != 0 else { return }
        hear(sound.moved(by: steps), said: true)
    }

    /// The slider, as it is dragged: the level follows at once, and
    /// nothing of it is written in the log until it is let go
    /// (`soundChosen`).
    public func setSound(level: Double) {
        guard let sound else { return }
        hear(sound.at(level), said: false)
    }

    /// The slider was let go.
    public func soundChosen() {
        guard let sound, !closed else { return }
        note("sound: \(Self.words(sound)), by the slider")
    }

    /// Silent, the level kept; and back.
    public func toggleMute() {
        guard let sound else { return }
        hear(sound.toggled, said: true)
    }

    /// The engine gets its order, the level is kept for the next play,
    /// and the bar shows it.
    private func hear(_ now: Sound, said: Bool) {
        guard began != nil, !closed, failure == nil else { return }
        touched()
        if now != sound {
            sound = now
            sounds?.keep(now)
            engine.play(at: now)
            if said { note("sound: \(Self.words(now))") }
        }
        if phase.hasPicture, !tracksOpen { putBarUp(focus: .control(.playPause)) }
        refresh()
    }

    /// For the log: "65%", "silent, at 65%".
    private static func words(_ sound: Sound) -> String {
        sound.isMuted ? "silent, at \(sound.percent)%" : "\(sound.percent)%"
    }

    /// The engine listed the file's tracks: the first time with the
    /// file's own defaults on, and after that whenever one was switched.
    private func listed(_ tracks: [MediaTrack]) {
        let first = selection.tracks == nil
        let orders = selection.listed(tracks)
        note(first ? "tracks: \(TrackWords.inventory(of: tracks))" : "tracks now: \(TrackWords.summary(of: tracks))")
        for order in orders {
            let words = TrackWords.order(order.kind, track: order.track.flatMap { selection.track(order.kind, $0) })
            note(order.standsByDefault ? "nothing was chosen for \(request.playable.titleID): \(words), what this profile reads"
                : "kept choice: \(words)")
            engine.select(order.kind, track: order.track)
        }
        // What subtitles from outside the file would be for: counted
        // here, a line a file, before any are fetched.
        if first, let code = selection.languageNotInTheFile {
            note("subtitles: none in \(Phrasebook.english.languageName(of: code) ?? code) in this file, which this profile reads")
        }
    }

    /// The engine said what the file's picture is: its rate and its
    /// range, for the log.
    private func pictured(_ video: VideoFormat) {
        let isFirst = self.video == nil
        self.video = video
        note("picture: \(VideoWords.of(video))")
        if isFirst { follow(video) }
        refresh()
    }

    /// The TV set is asked to show the file at the file's own rate,
    /// where the Apple TV's setting allows it, and the
    /// start gate waits for its answer: a set is dark while it
    /// switches. Only while the gate still holds the picture: a set is
    /// not switched under a picture that plays (it would go dark in the
    /// middle of it, and the engine must draw nothing meanwhile), so a
    /// play whose gate is open asks nothing.
    private func follow(_ video: VideoFormat) {
        // For the next play of the title: what its file is.
        if let rate = DisplayRate.of(video.framesPerSecond) {
            pictures?.remember(RememberedPicture(framesPerSecond: rate, release: self.request.row.release), of: self.request.playable.titleID)
        }
        if let askedAhead {
            // The set was asked at the press, and has answered (the
            // file was not opened before it had). Where the file is
            // what was remembered, that is all.
            if DisplayRequest(showing: video) == askedAhead { return }
            note("display: \(DisplayWords.notAsRemembered(video, asked: askedAhead))")
        }
        guard let request = DisplayRequest(showing: video) else {
            said(display: DisplayWords.nothingToAsk(for: video), short: "TV not asked (no rate to ask for)")
            return
        }
        let standing = display.standing
        guard standing.permission == .allowed else {
            said(display: DisplayWords.notAsked(standing), short: DisplayWords.short(standing))
            return
        }
        guard !gate.isOpen else {
            said(display: "not asked: the picture was already playing when the file said what it is",
                 short: "TV not asked (already playing)")
            return
        }
        displaySettles = true
        displayAsked = true
        displaySaid = "TV asked for \(VideoWords.rate(request.hertz)) Hz (no answer before the play was left)"
        refresh()
        following = Task { [weak self, display] in
            let answer = await display.match(request)
            guard let self else { return }
            displaySettles = false
            said(display: DisplayWords.of(answer, to: request), short: DisplayWords.short(answer, to: request))
            refresh()
        }
    }

    private func said(display words: String, short: String) {
        displaySaid = short
        guard !closed else { return }
        note("display: \(words)")
    }

    /// The engine listed the file's own chapters. One of them may be its
    /// intro (`IntroSkip`) and one its recap (`RecapSkip`): the screen
    /// then offers to go past it, and nobody else's word on it counts
    /// (`SkipPlan`). And one may be its credits (`EndCredits`): the next
    /// episode is offered from there, and the file counts as watched
    /// from there, whatever the server says of them (`CreditsPlan`).
    private func marked(_ chapters: [Chapter]) {
        self.chapters = chapters
        plan.marked(chapters)
        guard !chapters.isEmpty else {
            note("chapters: none in this file, so no intro to skip")
            return
        }
        if let intro = plan.intro, intro.origin == .chapters {
            let names = chapters.prefix(8).map { $0.name ?? "unnamed" }.joined(separator: ", ")
            note("chapters: \(chapters.count) (\(names)\(chapters.count > 8 ? ", …" : "")); the intro is \(Self.clock(intro.start)) to \(Self.clock(intro.end))")
        } else {
            note("chapters: \(chapters.count), none of them called an intro")
        }
        if let recap = plan.recap, recap.origin == .chapters {
            note("chapters: the recap is \(Self.clock(recap.start)) to \(Self.clock(recap.end))")
        }
        findCredits()
    }

    /// Asked when the chapters are listed and when the file's length is
    /// known, whichever comes last: the credits are a chapter of the
    /// file's second half. And when the server answered, and as the
    /// play goes: where the file names none, the server's word is
    /// taken once the length is known and no offer is on the screen.
    private func findCredits() {
        switch creditsPlan.settle(chapters: chapters, duration: duration, shown: screen.next != nil) {
        case .took(let mark) where mark.origin == .chapters:
            note("chapters: the credits begin at \(Self.clock(mark.start)) of \(Self.clock(duration))")
        case .took(let mark):
            note("credits: begin at \(Self.clock(mark.start)) of \(Self.clock(duration)), from \(mark.words)")
        case .refused(let told):
            note("credits: the server's \(Self.clock(told.start)) is not where a file of \(Self.clock(duration)) can begin its credits "
                + "(its second half, and not its very end): not taken")
        case nil:
            break
        }
    }

    private func togglePause(source: String) {
        guard began != nil, !closed, failure == nil else { return }
        // At the end there is nothing to pause: the button starts what follows.
        guard !atEnd else {
            // Under the question, its button under the focus.
            if let asking { answer(asking) } else { playNext() }
            return
        }
        let at = now()
        if let last = lastToggle, at.timeIntervalSince(last) < Self.samePress {
            note("\(source): play/pause ignored, \(Int(at.timeIntervalSince(last) * 1000)) ms after the last one (the same press twice)")
            return
        }
        lastToggle = at
        putBarUp(focus: .control(.playPause))
        guard gate.isOpen else {
            // The engine is paused already, by the gate.
            userWantsPause.toggle()
            note(userWantsPause ? "\(source): pause during the start gate: it will stay paused" : "\(source): play during the start gate")
            refresh()
            return
        }
        // Logged, so that a pause nobody pressed can be told from one
        // somebody did (the remote, the TV over HDMI-CEC, a phone).
        note("\(source): play/pause")
        askedPause = !pausedByUser
        engine.setPaused(!pausedByUser)
    }

    // MARK: the system

    private func system(_ event: SystemEvent) {
        guard !closed else { return }
        switch event {
        case .command(let command):
            note("system command: \(command.rawValue)")
            // A press all the same: the TV's own remote, a phone.
            touched()
            switch command {
            case .toggle:
                togglePause(source: "system")
            case .play, .pause:
                let pause = command == .pause
                if gate.isOpen {
                    askedPause = pause
                    engine.setPaused(pause)
                } else {
                    userWantsPause = pause
                }
            }
        case .active(let active):
            note(active ? "system: the app became active" : "system: the app will resign active")
            // A release the app will not hear: the hold is over, and
            // the picture stays where it is.
            if !active { (held, heldSince) = (nil, nil) }
            report(counter.appActiveChanged(active, at: now()))
            // Not sooner than this: a decoder made while the app is
            // still on its way to the front may be refused as the old one was.
            if active, pictureIsStale {
                pictureIsStale = false
                if failure == nil { engine.renewPicture() }
            }
        case .inFront(let inFront):
            note(inFront ? "system: the app will enter the foreground" : "system: the app entered the background")
            if inFront { cameBack() } else { left() }
        case .note(let text):
            note("system: \(text)")
        }
        refresh()
    }

    /// The app went into the background with this play on the screen.
    /// What is done is `LeavingTheApp`'s; the place is kept at once,
    /// since tvOS may end an app it has frozen without a word.
    private func left() {
        guard began != nil, !away else { return }
        away = true
        pictureIsStale = true
        let pauseAsked = gate.isOpen ? askedPause : userWantsPause
        let verdict = LeavingTheApp.verdict(failed: failure != nil, atEnd: atEnd, startIsOver: gate.isOpen, pauseAsked: pauseAsked)
        leaving = verdict
        switch verdict {
        case .pauses:
            askedPause = true
            engine.setPaused(true)
            // Whoever comes back finds the bar with Play under the focus.
            if !tracksOpen { barFocus = .control(.playPause) }
            note("the app is left at \(Self.clock(counter.position)): the play is paused there, until somebody is back and presses play")
        case .waitsAtItsStart:
            userWantsPause = true
            note("the app is left before the picture came: nothing is set playing until the app is in front again")
        case .nothing(let why):
            note("the app is left: nothing to pause (\(why))")
        }
        if counter.playbackStarted, !atEnd, failure == nil { keepProgress() }
    }

    /// The app is in front again. A play that was paused there stands
    /// paused, and a pause shows the bar: it is not started for
    /// anybody. A start that was held goes on as if it had not been.
    private func cameBack() {
        guard away else { return }
        away = false
        defer { leaving = nil }
        guard failure == nil, !atEnd else { return }
        switch leaving {
        case .pauses where askedPause:
            note("the app is in front again: the play stands paused at \(Self.clock(counter.position)), where it was left")
        case .waitsAtItsStart where !counter.playbackStarted:
            note("the app is in front again: the start goes on")
            userWantsPause = false
            // The start got ready meanwhile and was kept from playing.
            if gate.isOpen, askedPause {
                askedPause = false
                engine.setPaused(false)
            }
        default:
            break
        }
    }

    // MARK: the engine

    func handle(_ timed: TimedEngineEvent) {
        guard !closed else { return }
        let at = timed.at
        switch timed.event {
        case .firstFrame:
            counter.firstFrame()
            if resumedAt != nil { counter.seekLanded() }
            firstFrameAfter = began.map { at.timeIntervalSince($0) }
            note(String(format: "first frame after %.1f s", firstFrameAfter ?? 0))
            syncHost()
        case .position(let value):
            report(counter.positionChanged(value, at: at))
            if let past = skippingPast, !past.isOffered(at: value) { skippingPast = nil }
            // Back from an end the player never named: it will not name
            // its being over either.
            if let told = endToldByPauseAt, value < told - Self.backFromTheEnd {
                endToldByPauseAt = nil
                ended(false, at: at)
            }
            // The picture moves again once the player has landed there and
            // then says a position: one said before that is the end's own
            // (the file's length, right after the end that was none).
            if let reopening, reopening.landed { cameBack(at: value) }
            countDownInCredits(aSecondPassed: false)
            // The screen's clock moves in whole seconds.
            if value.rounded(.down) != screen.position.rounded(.down) { screen.position = value }
        case .duration(let value):
            duration = value
            findCredits()
            syncHost()
        case .paused(let paused):
            // Until the gate opens the pause is the app's, not the user's.
            guard gate.isOpen else { return }
            note("pause=\(paused ? "yes" : "no") at \(Self.clock(counter.position))")
            report(counter.userPauseChanged(paused, at: at))
            pausedByUser = paused
            if paused, pausedItselfAtTheEnd {
                note("the player paused itself at the file's end and named no end of file: this is the end")
                endToldByPauseAt = counter.position
                ended(true, at: at)
            }
            // A pause and a play again, in the middle of the file.
            if counter.playbackStarted, !atEnd, reopening == nil { tellElsewhere(paused ? .left : .playing) }
            syncHost()
        case .starved(let value):
            starved = value
            counter.starvedChanged(value)
        case .seekLanded:
            counter.seekLanded()
            skippingPast = nil
            reopening?.landed = true
            // A paused picture does not move on: its first frame there is the sign.
            if reopening != nil, askedPause { cameBack(at: counter.position) }
            syncHost()
        case .endOfFile(let eof):
            // From here on the player says itself when the end is over.
            endToldByPauseAt = nil
            ended(eof, at: at)
        case .pulse(let blocked, let on):
            let events = counter.pulse(readBlocked: blocked, at: at)
            // A held arrow keeps the bar, and its knob runs with the pulse.
            if held != nil {
                barUntil = now().addingTimeInterval(Self.barStays)
                picture()
            }
            guard !events.isEmpty || blocked != readBlocked || on != waitingOn || hasNotStarted || held != nil || reopening != nil else { return }
            readBlocked = blocked
            waitingOn = on
            report(events)
        case .sample(let sample):
            sampled(sample)
        case .glance(let sample):
            glanced(sample)
        case .tracks(let tracks):
            listed(tracks)
        case .chapters(let chapters):
            marked(chapters)
        case .video(let video):
            pictured(video)
        case .note(let text):
            note(text)
        case .said(let word, let nothingHere):
            said(word, nothingHere: nothingHere)
        case .failed(let sentence):
            fail(sentence)
        }
        checkTheStart()
        checkTheReopening()
        skipByItselfIfDue()
        refresh()
    }

    /// The file is at its end, or no longer.
    private func ended(_ eof: Bool, at: Date) {
        // Told already, by the player's own pause there.
        if eof, atEnd { return }
        report(counter.endOfFileChanged(eof, duration: duration, at: at))
        // An end the file was opened again after is not the end.
        atEnd = eof && reopening == nil
        syncHost()
    }

    /// The player's pause that nobody asked for, in the file's last
    /// seconds, is its own at the end of the file (it keeps the last
    /// picture and pauses there). It says "end of file" too, but for
    /// one case: a jump that lands in the file's last seconds, which it
    /// plays out and pauses after without that word (seen at
    /// 29:17 of 29:19). The pause is then all there is to go by. An end
    /// short of the file's last seconds is not this: the player names
    /// that one, and the file is opened again there.
    private var pausedItselfAtTheEnd: Bool {
        !askedPause && !atEnd && reopening == nil && duration > 0 && counter.position >= duration - StallCounter.endIsWithin
    }

    /// A version that has delivered nothing in its first minute.
    private func checkTheStart() {
        guard hasNotStarted else { return }
        didNotStart = true
        note("nothing of this version arrived in \(Int(Self.startsWithin)) s (waiting on \(waitingOn ?? "nothing"))")
    }

    // MARK: what the server says in place of the file

    /// `not-yet` and `busy` are waited out, by the download and within
    /// the minute a version has. A version the server cannot get, or
    /// will not give, has not started, and nobody waits a minute to find
    /// that out; in the middle of a film the first is waited out too. An
    /// address that is over is the file's old one: it has another.
    private func said(_ word: PlayWord, nothingHere: Bool) {
        switch word {
        case .notYet, .busy:
            break
        case .unavailable, .refused:
            hasNothingToSend(word, nothingHere: nothingHere)
        case .ended:
            listAgain(nothingHere: nothingHere)
        }
    }

    private func hasNothingToSend(_ word: PlayWord, nothingHere: Bool) {
        guard nothingHere, !didNotStart, failure == nil, !counter.playbackStarted else { return }
        didNotStart = true
        note("the server said \"\(word.rawValue)\" of this version, and nothing of it is here")
    }

    /// Asks the server once what it has for this film or episode, and
    /// goes on with the same file from its new address. What of it is
    /// here plays on meanwhile.
    private func listAgain(nothingHere: Bool) {
        guard failure == nil, !closed, listingAgain == nil else { return }
        let here = nothingHere ? 0 : sample?.localBytes ?? 0
        if let before = listedAgainWith, here <= before {
            isGone(nothingHere: nothingHere)
            return
        }
        listedAgainWith = here
        note("the server said \"ended\" of this file's address: it is asked for the file's new one")
        listingAgain = Task { [source, request, weak self] in
            let outcome: Result<[StreamRow], any Error>
            do { outcome = .success(try await source.rows(for: request.playable)) } catch { outcome = .failure(error) }
            guard let self, !Task.isCancelled, !self.closed else { return }
            self.listingAgain = nil
            switch outcome {
            case .success(let rows):
                if let row = rows.first(where: { FileKey(playable: request.playable, row: $0) == request.fileKey }) {
                    self.note("the server listed this file again: the play goes on from its new address")
                    self.request = request.listedAgain(as: row)
                    self.engine.goOn(as: self.request)
                } else {
                    self.isGone(nothingHere: nothingHere)
                }
            case .failure(let error):
                self.fail("The server could not be asked for this file again: \((error as? Failure)?.message ?? "something unexpected went wrong").")
            }
            self.refresh()
        }
    }

    /// The file is in the server's list no longer.
    private func isGone(nothingHere: Bool) {
        hasNothingToSend(.ended, nothingHere: nothingHere)
        fail("The server said \"ended\" and has this file no longer.")
    }

    /// The start gate, asked with what the engine just said.
    private func lookAtTheGate(_ s: EngineSample) {
        guard !gate.isOpen, !displaySettles, case .open(let reason) = gate.check(s, firstFrameShown: firstFrameAfter != nil) else { return }
        note(String(format: "start gate open after %.1f s: %@", began.map { now().timeIntervalSince($0) } ?? 0, reason))
        if userWantsPause {
            report(counter.userPauseChanged(true, at: now()))
            pausedByUser = true
            askedPause = true
            syncHost()
        } else {
            engine.setPaused(false)
        }
    }

    /// A look between the seconds while the first picture is held: for
    /// the gate alone. No second passed, and nothing is counted.
    private func glanced(_ s: EngineSample) {
        guard !gate.isOpen else { return }
        sample = s
        waitingOn = s.waitingOn
        readBlocked = s.readBlocked
        if let ahead = s.ahead { maxAhead = max(maxAhead, ahead) }
        lookAtTheGate(s)
    }

    private func sampled(_ s: EngineSample) {
        sample = s
        samples += 1
        if atEnd, let left = countdown {
            // The seconds are not counted where nobody sees them: the
            // next episode does not start in an app that was left.
            if !away {
                countdown = left - 1
                if left - 1 <= 0 { goOn(byItself: true) }
            }
        } else {
            countDownInCredits(aSecondPassed: true)
        }
        waitingOn = s.waitingOn
        readBlocked = s.readBlocked
        if let ahead = s.ahead { maxAhead = max(maxAhead, ahead) }
        if !gate.isOpen, let began {
            estimate.sampled(ahead: s.ahead, at: now().timeIntervalSince(began), gate: StartGate.seconds)
        }
        lookAtTheGate(s)
        prepareNext()
        findCredits()
        askAgainWhatCanBeSkipped()
        askAgainWhereTheCreditsAre()
        if samples % Self.logEvery == 0, failure == nil {
            note(numbers)
            if counter.playbackStarted, !pausedByUser, !atEnd {
                // tvOS may never deliver the exit: the position is kept as
                // the play goes.
                keepProgress()
            }
        }
    }

    private func report(_ events: [StallCounter.Event]) {
        for event in events {
            switch event {
            case .playbackBegan:
                playingAfter = began.map { now().timeIntervalSince($0) }
                aheadAtStart = sample?.ahead
                note(String(format: "playing after %.1f s with %.1f s ahead", playingAfter ?? 0, aheadAtStart ?? 0))
                tellTheServer()
                tellElsewhere(.playing)
                lookAhead()
                askWhatCanBeSkipped()
            case .began(let kind, let number, let dataWait):
                let name = kind == .stall ? "STALL #\(number)" : Self.name(kind)
                note(String(format: "%@: position frozen at %.1f s · ahead %.0f s · %@ · read blocked %@ · waiting on %@",
                            name, counter.position, sample?.ahead ?? 0, dataWait ? "waiting for data" : "not waiting for data",
                            readBlocked ? "yes" : "no", waitingOn ?? "nothing"))
            case .ended(let kind, let seconds, let why, let dataWait):
                note(String(format: "%@ over after %.1f s (%@; %@)", Self.name(kind), seconds, why,
                            dataWait ? "waiting for data" : "not a data wait"))
            case .retracted:
                note("stall retracted: it was the end of the file")
            case .endedEarly(let position, let duration):
                endedEarly(at: position, of: duration)
            case .endOfFile:
                note("end of file")
                if let next, nextIsAFilm {
                    asking = .goOn
                    note("next film: \(next.heading) is suggested at the end of the file, \"Play\" under the focus; nothing starts by itself")
                } else if let next, waitsForAnAnswer() {
                    asking = .goOn
                    note("still watching? asked at the end of the file: \(next.heading) waits for the answer")
                } else if let next {
                    // Seconds already counted before the end are not counted again.
                    let left = min(creditsCountdown ?? Self.nextStartsAfter, Self.nextStartsAfter)
                    countdown = left
                    note("next: \(next.heading) starts in \(left) s")
                } else {
                    isOver = true
                }
            }
        }
    }

    /// Not yet said, and true.
    private var hasNotStarted: Bool {
        guard !didNotStart, failure == nil, !counter.playbackStarted,
              (sample?.localBytes ?? 0) == 0, let began else { return false }
        return now().timeIntervalSince(began) >= Self.startsWithin
    }

    /// The playback tap: fired once, when the picture first moves. The
    /// play does not wait for it, and its failure is a line in the log.
    private func tellTheServer() {
        guard telling == nil else { return }
        telling = Task { [tap, request, weak self] in
            do {
                try await tap.started(request)
                self?.note("the server was told that this plays")
            } catch let failure as Failure {
                self?.note("the server was not told that this plays: \(failure.message)")
            } catch {
                self?.note("the server was not told that this plays")
            }
        }
    }

    /// Where the play is, into the history: a position to come back to,
    /// or "watched" once the credits are reached. A play left in its
    /// first seconds changes nothing that was kept.
    ///
    /// An episode left for the next one counts as watched wherever that
    /// was: "Next episode" says so, and no place
    /// is kept in it.
    /// What was kept; nil where the play is too early to leave anything.
    @discardableResult
    private func keepProgress() -> WatchEntry? {
        let watched: Bool
        let position: Double
        if handOver != nil, duration > 0 {
            (watched, position) = (true, 0)
        } else {
            switch ResumePoint.verdict(position: counter.position, duration: duration, credits: credits) {
            case .tooEarly: return nil
            case .resume(let at): (watched, position) = (false, at)
            case .watched: (watched, position) = (true, 0)
            }
        }
        let entry = WatchEntry(playable: request.playable, title: request.title, episode: request.episode,
                               position: position, duration: duration, watched: watched, at: now(),
                               release: request.row.release)
        history.record(entry)
        return entry
    }

    /// A moment of this play, for the service the history is shared
    /// with: a film or an episode of the catalogue's, with a length to
    /// say how far in it is. A file played by its address is nobody's
    /// business elsewhere.
    private func tellElsewhere(_ moment: SharedMoment) {
        guard let elsewhere, let title = request.title, duration > 0 else { return }
        elsewhere.tell(moment, of: SharedPlay(playable: request.playable, title: title, part: counter.position / duration), at: now())
    }

    /// Asks what follows this episode, while it plays: the server where
    /// it says so, else the catalogue. The end of the file then knows
    /// what to offer without waiting.
    private func lookAhead() {
        guard lookingAhead == nil else { return }
        guard request.episode != nil else {
            lookAheadForAFilm()
            return
        }
        lookingAhead = Task { [catalogue, request, whatFollows, weak self] in
            let next = await NextEpisode.intent(after: request, said: whatFollows, catalogue: catalogue)
            guard !Task.isCancelled, let self, !self.closed else { return }
            self.next = next
            self.note(next.map { "next: \($0.heading) follows" } ?? "next: nothing follows this")
            self.prepareNext()
        }
    }

    /// Asks the server what this film leads to, while it plays: the
    /// next film of its collection, where that has something to play,
    /// is what the film's end suggests (`FollowingFilm`).
    private func lookAheadForAFilm() {
        guard let related, request.title?.kind == .film else { return }
        lookingAhead = Task { [request, history, weak self] in
            let at = self?.now() ?? Date()
            let outcome = await FollowingFilm.after(request, related: related, history: history, now: at)
            guard !Task.isCancelled, let self, !self.closed else { return }
            switch outcome {
            case .follows(let suggestion):
                self.next = suggestion.intent
                self.nextCollection = suggestion.collection
                let of = suggestion.collection.isEmpty ? "its collection" : "\"\(suggestion.collection)\""
                self.note("next film: \(suggestion.intent.heading) follows in \(of); it is suggested at the end, and nothing is fetched for it")
            case .notHere(let film):
                self.note("next film: \(film.name) follows and has nothing to play yet: nothing is suggested")
            case .nothing:
                self.note("next film: nothing follows this")
            }
        }
    }

    /// Once this play's file is whole on the device and an episode
    /// follows: the server is asked what it has for that episode (the one
    /// stream list its play would ask for, asked early, which also has
    /// the server fetch it), a version is taken as a press of Play would
    /// take it, and the engine keeps that file ready. The hand-over then
    /// carries the version, and asks the server nothing.
    ///
    /// A file that is here a part at a time is never whole: the link, and
    /// the room there is, are its.
    private func prepareNext() {
        guard preparing == nil, !closed, failure == nil, sample?.complete == true,
              let following = next, following.row == nil, following.episode != nil else { return }
        note("next: this file is whole, asking the server for \(following.heading)")
        preparing = Task { [source, weak self] in
            let outcome = await Loadable.outcome { try await source.rows(for: following.playable) }
            guard !Task.isCancelled, let self, !self.closed else { return }
            switch outcome {
            case .loaded(let rows):
                guard let choice = VersionChoice.pick(from: rows, preferring: self.request.row.release) else {
                    self.note("next: nothing to keep ready among \(rows.count) row(s) from the server")
                    return
                }
                self.note("next: keeping \(following.heading) ready: \(choice.row.resolution ?? "?") \(choice.row.release) (\(choice.why.rawValue), of \(rows.count))")
                self.next = following.prepared(with: choice.row)
                self.keepsNextReady = true
                self.askAgainNowTheServerHasAnotherEpisode()
                self.keptSince = self.now()
                self.engine.keepReady(PlaybackRequest(playable: following.playable, row: choice.row, heading: following.heading,
                                                      title: following.title, episode: following.episode))
            case .failed(let why):
                // The next episode then starts as any play does, from the network.
                self.note("next: the server could not be asked, nothing is kept ready: \(why)")
            case nil, .idle, .loading:
                break
            }
        }
    }

    /// Where the credits begin, by whoever's word counts; nil: nobody
    /// says, or the file's length is not known yet.
    private var credits: Double? { creditsPlan.mark?.start }

    /// Where the next episode is offered from: where the file's own
    /// chapters say its credits begin; in a file that names none,
    /// where the server found them by the picture, and its last part
    /// once somebody jumped into it, whichever comes first.
    private var offeredFrom: Double? {
        if creditsPlan.areNamed { return credits }
        let jumped = jumpedToTheEnd && duration > 0 ? ResumePoint.watchedFrom(duration: duration) : nil
        return [credits, jumped].compactMap { $0 }.min()
    }

    /// Whether the seconds to the next episode run there: in credits
    /// the file names itself, and after a jump to the end. Where only
    /// the server's reading of the picture says the credits are, the
    /// next episode is offered and waits for a press.
    private var countsDownInCredits: Bool {
        !nextIsAFilm && (creditsPlan.mark?.startsTheNextByItself == true || jumpedToTheEnd)
    }

    /// For the log: where the next episode's offer stands, by whose
    /// word it is there.
    private var offerPlace: (inside: String, from: String, at: String) {
        if creditsPlan.areNamed { return ("in the credits", "the credits", "at the credits") }
        if !jumpedToTheEnd, creditsPlan.mark != nil {
            return ("in the credits the server found", "the credits the server found", "at the credits the server found")
        }
        return ("near the end", "near the end", "near the end")
    }

    /// The picture is in that part, and an episode follows.
    private var inCredits: Bool {
        !atEnd && failure == nil && handOver == nil && next != nil && (offeredFrom.map { counter.position >= $0 } ?? false)
    }

    /// While the credits play the next episode starts by itself, some
    /// seconds after they began, unless Menu was pressed to watch them.
    /// The seconds run only while the
    /// picture does: not on a pause or a wait, and not under the panel.
    /// Out of the credits and in again, they begin again, as they do at
    /// every jump there. The same after a jump to the end of a file
    /// that names no credits. Credits only the server found by the
    /// picture count nothing down.
    private func countDownInCredits(aSecondPassed: Bool) {
        guard inCredits, countsDownInCredits, !watchesCredits, let next else {
            creditsCountdown = nil
            return
        }
        // A long sitting that nobody touched: nothing starts by itself,
        // the credits play out, and the end of the file asks.
        guard !waitsForAnAnswer() else {
            creditsCountdown = nil
            return
        }
        // Somebody holding an arrow is looking for a place.
        guard phase == .playing, !tracksOpen, held == nil, !away else { return }
        guard let left = creditsCountdown else {
            creditsCountdown = Self.nextStartsInCreditsAfter
            note("next: \(next.heading) starts in \(Self.nextStartsInCreditsAfter) s, "
                + (creditsPlan.areNamed ? "from the credits at \(Self.clock(counter.position))"
                    : "after a jump to \(Self.clock(counter.position)), near the end"))
            return
        }
        guard aSecondPassed else { return }
        creditsCountdown = left - 1
        if left - 1 <= 0 {
            note(creditsPlan.areNamed ? "next: nobody stopped it in the credits" : "next: nobody stopped it near the end")
            goOn(byItself: true)
        }
    }

    /// The sitting has been long and nobody has pressed anything:
    /// the next episode does not start by itself, and the end
    /// of this one asks whether anybody is still watching. Said once in
    /// the log; a press anywhere takes it back.
    private func waitsForAnAnswer() -> Bool {
        guard next != nil, sitting.isDue(at: now()) else {
            saidItWaits = false
            return false
        }
        if !saidItWaits {
            saidItWaits = true
            note("still watching: \(sitting.words(at: now())): the next episode does not start by itself")
        }
        return true
    }

    /// One of the question's buttons, pressed: the next episode, or out
    /// of the player to the page it was opened from.
    private func answer(_ answer: PlayerScreen.StillWatching.Answer) {
        switch answer {
        case .goOn:
            note(nextIsAFilm ? "remote: Play, at the next film's card" : "remote: Continue, at the question")
            goOn(byItself: false)
        case .stop:
            note(nextIsAFilm ? "remote: Back, at the next film's card" : "remote: Stop, at the question: the sitting ends here")
            asking = nil
            isOver = true
        }
        refresh()
    }

    /// The play is being left where the next episode is what follows: at
    /// the end of the file, in its credits, where it counts as watched,
    /// or for the next episode itself, from anywhere.
    private var leavesAtTheEnd: Bool {
        handOver != nil || atEnd || ResumePoint.verdict(position: counter.position, duration: duration, credits: credits) == .watched
    }

    /// The player ended the stream short of the file's end. Nothing of
    /// the file says it ends there, so it is opened again at that
    /// place, by itself: a read that failed under the player once
    /// (a play was once lost to "the player gave up on the stream",
    /// in a file that was sound) costs a moment's wait and not the
    /// play. A file that is broken there ends there again at once, and
    /// after `reopens` times in a minute that is what the screen says.
    private func endedEarly(at position: Double, of duration: Double) {
        let at = now()
        let stopped = "The player gave up on the stream at \(Self.clock(position)) of \(Self.clock(duration))"
        reopenedAt.removeAll { at.timeIntervalSince($0) > Self.reopensWithin }
        guard failure == nil, reopenedAt.count < Self.reopens else {
            reopening = nil
            fail(reopenedAt.isEmpty ? "\(stopped)." : "\(stopped), and again after the file was opened there \(reopenedAt.count) times.")
            return
        }
        reopenedAt.append(at)
        reopening = (since: at, at: position, landed: false)
        note("the player ended the stream at \(Self.clock(position)) of \(Self.clock(duration)), short of the file's end: "
            + "the file is opened again there (\(reopenedAt.count) of \(Self.reopens) within a minute)")
        // A seek like any other: the wait after it is not a stall.
        counter.seekBegan()
        engine.seek(to: position)
        // The engine paused itself at what it took for the end.
        engine.setPaused(askedPause)
    }

    /// The picture is moving again in a file that was opened again.
    private func cameBack(at position: Double) {
        guard reopening != nil else { return }
        reopening = nil
        note("the file plays on from \(Self.clock(position))")
    }

    /// A file opened again whose picture does not come.
    private func checkTheReopening() {
        guard let reopening, failure == nil, now().timeIntervalSince(reopening.since) > Self.reopenedWithin else { return }
        self.reopening = nil
        fail("The player gave up on the stream at \(Self.clock(reopening.at)) of \(Self.clock(duration)), "
            + "and showed nothing in \(Int(Self.reopenedWithin)) s after the file was opened again there.")
    }

    private func fail(_ sentence: String) {
        guard failure == nil else { return }
        failure = sentence
        note("FAILED: \(sentence)")
        syncHost()
    }

    private func syncHost() {
        host.update(holding: !pausedByUser && !atEnd && failure == nil, position: counter.position, duration: duration)
    }

    // MARK: what the screen says

    private func refresh() {
        var next = screen
        next.duration = duration
        next.stalls = counter.stalls
        next.stallSeconds = counter.stallSeconds
        if let sample {
            // Parts of a file say nothing of where they lie on its line.
            if !sample.inParts, let size = sample.sizeBytes, size > 0 {
                next.localFraction = min(1, Double(sample.localBytes) / Double(size))
            } else {
                next.localFraction = nil
            }
        }
        next.phase = phase
        next.status = status(in: next.phase)
        next.detail = detail(in: next.phase)
        next.loading = loading(in: next.phase)
        next.patience = patience(in: next.phase)
        next.connection = ConnectionFacts.list(of: request.row, sample: sample, waitingOn: waitingOn,
                                               gateOpen: gate.isOpen, stalls: counter.stalls, stallSeconds: counter.stallSeconds,
                                               in: phrases.connection)
        next.firstFrameShown = firstFrameAfter != nil
        next.tracks = selection.menu(in: phrases)
        if next.phase == .failed || next.phase == .ended { tracksOpen = false }
        next.showsTracks = tracksOpen
        next.tracksFocus = tracksFocus
        next.subtitleLook = look
        // Under the panel there is no bar: the remote is the panel's.
        next.showsBar = !tracksOpen && (next.phase == .paused
            || (next.phase.hasPicture && (barUntil.map { now() < $0 } ?? false)))
        if next.showsBar != lifted {
            lifted = next.showsBar
            engine.liftSubtitles(lifted)
        }
        // The intro or the recap, while it plays. An offer that is up
        // stays that part's until the play is out of it.
        let mayOffer = skippingPast == nil && !tracksOpen && (next.phase == .playing || next.phase == .paused)
        let part = mayOffer ? plan.offered(at: counter.position) : nil
        let offersSkip = part != nil
        if let part, screen.skip == nil || offered?.kind != part.kind { note("skip \(part.name) offered at \(Self.clock(counter.position))") }
        offered = part
        next.skip = part.map { $0.kind == .intro ? phrases.player.skipIntro : phrases.player.skipRecap }
        // "Intro skipped", for its moment after one was gone past by itself.
        if !(skippedUntil.map { now() < $0 } ?? false) || !next.phase.hasPicture { skippedUntil = nil }
        next.skipped = skippedUntil == nil ? nil : phrases.player.introSkipped
        next.controls = next.showsBar ? controls(skip: part?.kind) : []
        next.sound = sound
        next.pictureShape = video?.shownShape
        next.canDo = next.phase.hasPicture && !closed ? controls(skip: part?.kind) : []
        // A button that went from under the focus (the intro is over): play/pause has it.
        if case .control(let control) = barFocus, next.showsBar, !next.controls.contains(control) {
            barFocus = .control(.playPause)
        }
        next.barFocus = barFocus
        // A hold is the line's, under the focus, in a bar that is up:
        // without any of them it is over, and nothing jumps.
        if !(next.showsBar && barFocus == .line) { (held, heldSince) = (nil, nil) }
        // A pointer's place is the bar's: with the bar gone, so is it.
        if !next.showsBar || held != nil { pointed = nil }
        next.pointed = nil
        if let held, let heldSince {
            let place = held.target(after: now().timeIntervalSince(heldSince))
            next.aim = PlayerScreen.LineAim(position: place, isForward: held.isForward)
            // The scene under the knob, or none: never one it has left.
            next.scene = scenes.picture(at: place)
        } else if let pointed, pointed.holdsTheKnob {
            next.aim = PlayerScreen.LineAim(position: pointed.place, isForward: pointed.place > counter.position)
            next.scene = pointedScenes.picture(at: pointed.place)
        } else {
            next.aim = nil
            next.scene = nil
            if let pointed {
                next.pointed = PlayerScreen.Pointed(position: pointed.place, scene: pointedScenes.picture(at: pointed.place))
            }
        }
        // A jump's mark, for its moment, over a picture with nothing
        // else on it: a bar or the panel that came up says more.
        if next.showsBar || tracksOpen || !next.phase.hasPicture || !(jumpUntil.map { now() < $0 } ?? false) {
            jump = nil
            jumpUntil = nil
        }
        next.jump = jump?.text == nil ? nil : jump
        if atEnd {
            next.next = failure == nil ? self.next.flatMap { intent in
                countdown.map { PlayerScreen.NextCard(intent: intent, startsIn: max(0, $0)) }
            } : nil
            next.question = failure == nil ? asking.flatMap { focus in
                self.next.map { PlayerScreen.StillWatching(intent: $0, focus: focus, collection: self.nextIsAFilm ? self.nextCollection : nil) }
            } : nil
        } else {
            next.question = nil
            // While the credits play the next episode is offered, with
            // the seconds until it starts by itself while they run.
            let offersNext = inCredits && !offersSkip && !tracksOpen && (next.phase == .playing || next.phase == .paused)
            let startsIn = next.phase == .playing ? creditsCountdown : nil
            let stays = startsIn == nil ? nil : (creditsPlan.areNamed ? phrases.player.menuWatchesTheCredits : phrases.player.menuKeepsWatching)
            next.next = offersNext ? self.next.map {
                PlayerScreen.NextCard(intent: $0, startsIn: startsIn, stays: stays, collection: nextIsAFilm ? nextCollection : nil)
            } : nil
            if let offered = next.next, screen.next == nil {
                note("next: \(offered.intent.heading) offered \(offerPlace.at), \(Self.clock(counter.position))")
            }
        }
        // An offer that went from under the focus (a jump back out of
        // the credits, the bar's seconds over): the line has it.
        if barFocus == .nextOffer, !(next.showsBar && next.next != nil && next.skip == nil && next.phase.hasPicture) {
            barFocus = .line
            next.barFocus = .line
        }
        if next != screen { screen = next }
    }

    /// A press of the remote puts the bar up, for a while. `focus`:
    /// where the remote is in it, if this press is what brought it up;
    /// a bar that is up keeps its focus.
    private func putBarUp(focus: PlayerScreen.BarFocus) {
        if !screen.showsBar { barFocus = focus }
        barUntil = now().addingTimeInterval(Self.barStays)
    }

    /// The bar's buttons, for what this file and this moment offer.
    private func controls(skip: Skippable.Kind?) -> [PlayerScreen.Control] {
        var list: [PlayerScreen.Control] = [.playPause]
        if let skip { list.append(skip == .intro ? .skipIntro : .skipRecap) }
        if next != nil, !nextIsAFilm, handOver == nil { list.append(.nextEpisode) }
        if let menu = selection.menu {
            if !menu.subtitles.isEmpty { list.append(.subtitles) }
            list.append(.audio)
        }
        return list
    }

    private var phase: PlayerScreen.Phase {
        if failure != nil { return .failed }
        // On its way back from an end that was none: a wait, like a seek's.
        if reopening != nil { return .seeking }
        if atEnd { return .ended }
        if !counter.playbackStarted {
            if sample == nil, firstFrameAfter == nil { return .opening }
            return .startGate
        }
        switch counter.frozen {
        case .stall: return .stalled
        case .seekWait, .trackWait: return .seeking
        case .backgroundWait, nil: return pausedByUser ? .paused : .playing
        }
    }

    private func status(in phase: PlayerScreen.Phase) -> String? {
        let words = phrases.player
        switch phase {
        case .failed:
            return failure.map { PlainWords.failure($0, in: phrases) }
        case .opening:
            if let start = startWords { return start }
            // The set is switching, and dark for a moment: it was said just before.
            if displaySettles { return words.matchingTheTV(episode: request.episode != nil) }
            return waitingOn.map { PlainWords.waiting(on: $0, in: words) } ?? words.gettingItFromTheServer
        case .startGate:
            if displaySettles { return words.matchingTheTV(episode: request.episode != nil) }
            if let start = startWords { return start }
            let lead = waitingOn.map { PlainWords.waiting(on: $0, in: words) }
                ?? (gate.isOpen ? words.starting : estimate.words(in: words).map(words.startingIn) ?? words.loading)
            return userWantsPause ? words.stayingPaused(lead) : lead
        case .stalled:
            if let waitingOn { return PlainWords.waiting(on: waitingOn, in: words) }
            return readBlocked || starved ? words.loading : words.pictureFroze
        case .seeking:
            return waitingOn.map { PlainWords.waiting(on: $0, in: words) } ?? words.loading
        case .playing, .paused, .ended:
            return nil
        }
    }

    /// What a start that has nothing yet says before anything else:
    /// that this version is not coming, or that the one before it did
    /// not and this is another.
    private var startWords: String? {
        if didNotStart { return phrases.player.notStarting }
        return request.attempt > 1 && (sample?.localBytes ?? 0) == 0 ? phrases.player.tryingAnother : nil
    }

    /// A start that has taken longer than a start does says so. One
    /// that will not come says that instead (`startWords`).
    private func patience(in phase: PlayerScreen.Phase) -> String? {
        guard phase == .opening || phase == .startGate, !gate.isOpen, !didNotStart, let began,
              now().timeIntervalSince(began) >= Self.longStart else { return nil }
        return phrases.player.takingLonger
    }

    /// The small print of a failure: the engine's own sentence. A
    /// wait's exact words and numbers are the connection's list.
    private func detail(in phase: PlayerScreen.Phase) -> String? {
        phase == .failed ? failure : nil
    }

    /// How far the start gate has filled, for a ring; nil where there is
    /// nothing to measure it by.
    private func loading(in phase: PlayerScreen.Phase) -> Double? {
        guard phase == .startGate else { return nil }
        if gate.isOpen { return 1 }
        guard let ahead = sample?.ahead else { return nil }
        return min(1, max(0, ahead / StartGate.seconds))
    }

    // MARK: the log

    private func note(_ text: String) {
        log.note("play: \(text)")
    }

    private static func name(_ kind: StallCounter.Kind) -> String {
        switch kind {
        case .stall: return "stall"
        case .seekWait: return "seek wait"
        case .trackWait: return "track wait"
        case .backgroundWait: return "background wait"
        }
    }

    private var numbers: String {
        var parts = ["pos \(Int(counter.position))/\(Int(duration)) s"]
        if let sample {
            parts.append(sample.ahead.map { String(format: "ahead %.0f s", $0) } ?? "ahead ?")
            parts.append(String(format: "link %.1f Mb/s", sample.bytesPerSecond * 8 / 1e6))
            parts.append(String(format: "local %.0f of %.0f MiB%@", Double(sample.localBytes) / 1_048_576,
                                Double(sample.sizeBytes ?? 0) / 1_048_576,
                                sample.complete ? " (whole file)" : sample.inParts ? " (a part at a time\(sample.resting ? ", full" : ""))" : ""))
            parts.append("waiting on \(sample.waitingOn ?? "nothing")")
            parts.append("\(sample.connections) connection(s), \(sample.hangs) hang(s)")
            if let kept = sample.kept { parts.append("next " + Self.words(kept)) }
        }
        parts.append(String(format: "stalls %d (%.1f s)", counter.stalls, counter.stallSeconds))
        return parts.joined(separator: " · ")
    }

    private var summary: String {
        var parts = [request.heading]
        parts.append(firstFrameAfter.map { String(format: "first frame %.1f s", $0) } ?? "no first frame")
        if let playingAfter {
            parts.append(String(format: "playing at %.1f s with %.0f s ahead", playingAfter, aheadAtStart ?? 0))
        }
        if let resumedAt { parts.append("resumed at \(Self.clock(resumedAt))") }
        if skippedByItself { parts.append("intro skipped by itself") }
        if let displaySaid { parts.append(displaySaid) }
        if scenesShown + scenesMissing > 0 {
            parts.append("pictures over the knob at \(scenesShown) place(s)" + (scenesMissing > 0 ? ", none at \(scenesMissing)" : ""))
        }
        parts.append(String(format: "stalls %d (%.1f s)", counter.stalls, counter.stallSeconds)
            + (counter.stallsNotData > 0 ? " of which \(counter.stallsNotData) not a data wait" : ""))
        if counter.seekWaits > 0 { parts.append(String(format: "seek waits %d (%.1f s)", counter.seekWaits, counter.seekWaitSeconds)) }
        if counter.trackWaits > 0 { parts.append(String(format: "track waits %d (%.1f s)", counter.trackWaits, counter.trackWaitSeconds)) }
        if counter.backgroundWaits > 0 {
            parts.append(String(format: "background waits %d (%.1f s)", counter.backgroundWaits, counter.backgroundSeconds))
        }
        parts.append("pos \(Int(counter.position))/\(Int(duration)) s")
        parts.append(String(format: "max ahead %.0f s", maxAhead))
        if let sample {
            parts.append(String(format: "local %.0f MiB%@", Double(sample.localBytes) / 1_048_576,
                                sample.complete ? " (whole file)" : sample.inParts ? " (a part at a time)" : ""))
            parts.append("\(sample.connections) connection(s), \(sample.hangs) hang(s)")
            if let fileKept { parts.append("file kept: \(fileKept)") }
            if keepsNextReady {
                // Removed by this play on leaving, or by the shelf
                // (it did not fit, or its download failed).
                parts.append(nextNotKept.map { "next not kept: \($0)" }
                    ?? "next kept ready: " + (sample.kept.map(Self.words) ?? "no, it was removed"))
            }
        }
        if let failure { parts.append("FAILED: \(failure)") }
        return parts.joined(separator: " · ")
    }

    private static func clock(_ seconds: Double) -> String { ClockText.of(seconds) }

    /// "812 of 1731 MiB", or "whole (1731 MiB)".
    private static func words(_ kept: EngineSample.Kept) -> String {
        let local = Double(kept.localBytes) / 1_048_576
        if kept.complete { return String(format: "whole (%.0f MiB)", local) }
        return String(format: "%.0f of %.0f MiB", local, Double(kept.sizeBytes ?? 0) / 1_048_576)
    }
}
