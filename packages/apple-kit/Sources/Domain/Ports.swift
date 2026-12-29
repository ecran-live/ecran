import Foundation

// The ports: what the app needs from the outside, in its own words. The
// screens know these and nothing behind them. Each has one adapter today
// (the server, the Keychain) and fakes in the tests.
//
// An adapter throws `Failure` for anything the screen should say, and
// `CancellationError` when the caller went away.

/// Where titles are found and described.
public protocol Catalogue: Sendable {
    func search(_ query: String) async throws -> SearchResults
    func detail(of title: Title) async throws -> TitleDetail
    /// One row to browse, in the catalogue's order.
    func titles(on shelf: ShelfQuery) async throws -> [Title]
    /// The rows of a page, top to bottom: the catalogue says which there
    /// are, and a page lists none of them before it has. It throws
    /// `NoCatalogue` where there is no catalogue to name any, as
    /// `search(_:)` does.
    func shelves(of page: ShelfPage) async throws -> [ShelfQuery]
}

/// Where the charts come from: what is watched now, as lists kept
/// elsewhere say it.
public protocol ChartSource: Sendable {
    /// A chart's titles as it was last made. It throws where there is
    /// no such list (yet), or it cannot be asked for.
    func titles(of chart: Chart) async throws -> ChartTitles
    /// Something newer than the lists it keeps is known (a title one
    /// of them marks has come): the next asking of each is of whoever
    /// makes them, not of what was kept.
    func renew()
}

public extension ChartSource {
    /// A source that keeps nothing.
    func renew() {}
}

/// Where it is known whether a title has anything to play yet: the
/// server looks for the charts' titles by itself, and for the ones it
/// is told somebody waits for.
public protocol ReleaseSource: Sendable {
    /// Says that these titles are waited for, and answers what is known
    /// of each so far: true, it has something to play; false, it has
    /// not. One nothing is known of yet is left out. It names titles
    /// and nothing else: not who waits.
    func here(_ titleIDs: [String]) async throws -> [String: Bool]
}

/// Where the titles a title's page leads to come from: its collection
/// and the titles like it.
public protocol RelatedSource: Sendable {
    /// What is known of the title's. Nil: nothing is (a server that
    /// does not answer this, or a title nobody knows anything like).
    /// It names the title and nothing else: not who looks at it. It
    /// throws `Failure` when the asking itself failed.
    func related(to title: Title) async throws -> RelatedTitles?
}

/// Where a playable's rows come from, already in the server's order.
public protocol StreamSource: Sendable {
    func rows(for playable: Playable) async throws -> [StreamRow]
}

/// Where the server's own rows for the home page come from.
public protocol RowSource: Sendable {
    func rows() async throws -> ServerRows
}

/// Where it is known which parts of an episode's file can be gone past
/// (its intro, its recap), for a file that does not say so itself.
public protocol SkipSource: Sendable {
    /// What is known of this play's file now. Nil: nothing can be asked
    /// about it (not a file of the server's own, or a server that does
    /// not answer this), now or later in the play. It throws `Failure`
    /// when the asking itself failed.
    func times(for request: PlaybackRequest) async throws -> SkipTimes?
}

/// Where a title's trailer can be played from.
public protocol TrailerSource: Sendable {
    /// Nil where the title names no trailer, or one that cannot be
    /// asked for. Asks nobody: the file is fetched when it is played.
    func trailer(of title: Title) -> Trailer?

    /// Says ahead that these titles' trailers are about to be wanted,
    /// so that their files are there when one is played (a file fetched
    /// only when it is played makes its first viewer wait for the whole
    /// fetch). `soon`: somebody is looking at the title now (the focus
    /// rests on it, its page is open); otherwise a row that came onto
    /// the screen. Titles that name no trailer are left out. It never
    /// fails: a trailer that was not made ready is fetched when played.
    func prepare(_ titles: [Title], soon: Bool) async
}

public extension TrailerSource {
    /// A source that has nothing to prepare.
    func prepare(_ titles: [Title], soon: Bool) async {}
}

/// Where the server the app is joined to is kept between launches: by
/// the ways that joined it, which alone know how.
public protocol ServerLinkStore: Sendable {
    func load() -> ServerLink?
    /// Nil forgets it. False when it could not be kept.
    @discardableResult
    func save(_ link: ServerLink?) -> Bool
}

/// What plays a file: one engine per play, made by the composition root.
/// It reports facts and takes orders; it decides nothing about the start
/// gate, what counts as a stall, or which track a kept choice means
/// (those are the screen model's).
public protocol PlaybackEngine: AnyObject, Sendable {
    /// Begins fetching and loading the file, paused on the local path
    /// until `setPaused(false)`. `position` is where to begin, in seconds;
    /// nil is the start. The events end once the engine has stopped.
    func start(_ request: PlaybackRequest, at position: Double?) -> AsyncStream<TimedEngineEvent>
    /// The file is fetched but not opened, and nothing is drawn, until
    /// `openPicture()`: the TV set is switching to the file's rate
    /// meanwhile, and a picture drawn into a set that is switching is
    /// the one thing reported to crash on this drawing path. It comes
    /// before `start`.
    func holdPicture()
    /// The set has answered: the file is opened as it would have been.
    /// Without a `holdPicture()` before it, nothing.
    func openPicture()
    func setPaused(_ paused: Bool)
    func seek(by seconds: Double)
    /// To a place in the file, in seconds from its beginning.
    func seek(to seconds: Double)
    /// Which of the file's tracks of a kind plays, by the number the
    /// engine listed it under (`EngineEvent.tracks`); nil: none of them
    /// (subtitles off).
    func select(_ kind: MediaTrack.Kind, track id: Int?)
    /// How the subtitles are drawn, from now on. It may come before `start`.
    func draw(subtitles look: SubtitleLook)
    /// Moves the subtitles up, clear of what the screen puts over the
    /// bottom of the picture, and back down.
    func liftSubtitles(_ lifted: Bool)
    /// How loud the file's sound is played, from now on, on a device
    /// whose app has a say in it. It may come before `start`. An engine
    /// that is never told plays as loud as the device does.
    func play(at sound: Sound)
    /// Keeps another file ready on the device, for the play that follows
    /// this one: fetched once this play's own file is whole (there is
    /// one connection at a time), and left on the device when this play
    /// stops, for the play of that file to take. Nil: what this play had
    /// kept ready is removed.
    func keepReady(_ request: PlaybackRequest?)
    /// The app was in the background and is in front again: the
    /// system takes from an app it sends there what decodes its
    /// picture, and the engine makes that anew, at the place the play
    /// is at, before a frame is asked of what is gone.
    func renewPicture()
    /// The same file from its new address, after the server said that
    /// the one it had is `ended`: what is on the device stays, and the
    /// picture does not stop while that lasts.
    func goOn(as request: PlaybackRequest)
    /// The picture at that place of the file, small, for the bar's knob
    /// while an arrow is held: the file's keyframe at or just before
    /// the place, taken from the device's own copy. Nil where there is
    /// none to be had: that part of the file is not on the device (yet, or
    /// any more, for one kept a part at a time), or it cannot be read this
    /// way. It asks nobody but the device's disk,
    /// and answers within a moment either way.
    func picture(near seconds: Double) async -> ScenePicture?
    /// Ends the play. A file kept ready for the next play stays.
    /// `keepingFile`: the play's own file stays on the device too, as
    /// much of it as is there and with its download going on, for the
    /// next play of that file to take (in place of anything kept
    /// ready); else it is removed from the disk. An engine that has
    /// nothing of the file on the device keeps nothing.
    func stop(keepingFile: Bool)
}

/// The system around the player: kept awake while a video plays, told
/// what is playing, and heard when it sends a command of its own.
@MainActor
public protocol PlaybackHost: AnyObject {
    func begin(title: String, onEvent: @escaping @MainActor (SystemEvent) -> Void)
    /// `holding`: the play wants the system awake (not paused by the
    /// user, not at the end of the file).
    func update(holding: Bool, position: Double, duration: Double)
    func end()
}

/// The TV set's mode during a play: asked to follow the file, where the
/// Apple TV's own setting allows it ("Match Content"), and given back
/// when the play is over. One for the app: it knows what the play
/// before asked for.
@MainActor
public protocol DisplayMatching: AnyObject {
    /// Whether the Apple TV's settings let an app ask at all, or the
    /// app has no screen to ask through, as found this moment.
    var standing: DisplayStanding { get }
    /// Asks the set for this and answers once it shows it, or will not:
    /// a set is dark for a second or more while it switches, and a play
    /// must not begin under that. It always answers, within seconds.
    func match(_ request: DisplayRequest) async -> DisplayAnswer
    /// The play is over, and no longer has the set. What the set then
    /// shows is the adapter's: it stays at the
    /// film's rate while the app's pages show (a play that is left has
    /// no dark screen after it), and goes back when the app is left.
    /// `anotherFollows`: the next play begins at once and is likely to
    /// ask for the same.
    func release(anotherFollows: Bool)
}

public extension DisplayMatching {
    var isAllowed: Bool { standing.permission == .allowed }
}

/// Tells the server that a file has begun to play: its one signal that
/// a click reached a playing video.
public protocol PlaybackTap: Sendable {
    /// Throws `Failure` when the server could not be told.
    func started(_ request: PlaybackRequest) async throws
}

/// What has been played on this device, and where each play stopped.
public protocol WatchHistory: Sendable {
    /// Newest first.
    func entries() -> [WatchEntry]
    func entry(of playable: Playable) -> WatchEntry?
    /// Keeps it as the newest; an older entry of the same playable goes.
    func record(_ entry: WatchEntry)
    func forget(_ playable: Playable)
    func forgetAll()
}

/// The service the watch history is shared with: an
/// account signed in to by a code, told what plays here, and asked what
/// was played elsewhere. Every call has a deadline and throws `Failure`.
public protocol HistorySharing: Sendable {
    func signInCode() async throws -> SignInCode
    /// Whether the code was entered yet. Asked no more often than the
    /// code says.
    func signIn(with code: SignInCode) async throws -> SignInStep
    /// A new pass for one about to run out. `Failure.Reason.signedOut`
    /// where the service will give none.
    func renew(_ pass: SharingPass) async throws -> SharingPass
    /// The pass is given back. A service that cannot be told is not
    /// waited for.
    func signOut(_ pass: SharingPass) async
    /// The account's name, as the settings say it.
    func accountName(_ pass: SharingPass) async throws -> String
    func tell(_ moment: SharedMoment, of play: SharedPlay, pass: SharingPass) async throws
    /// Plays finished here that were not told when they ended. What the
    /// service does not know is left out by it, and not an error.
    func tell(finished plays: [UntoldFinish], pass: SharingPass) async throws
    func marks(pass: SharingPass) async throws -> SharingMarks
    /// What was finished on any device after `since` (the newest, where
    /// nil), newest first.
    func finished(since: Date?, pass: SharingPass) async throws -> [PlayedElsewhere]
    /// The places left on any device.
    func left(pass: SharingPass) async throws -> [PlayedElsewhere]
}

/// What one profile keeps of its sharing, on this device: the account
/// it is signed in to (in the Keychain), how far the service's plays
/// were read, and what is still to be told.
public protocol SharingKeep: Sendable {
    func account() -> SharingAccount?
    /// Nil signs the profile out.
    func keep(_ account: SharingAccount?)
    func marks() -> SharingMarks
    func keep(_ marks: SharingMarks)
    func untold() -> [UntoldFinish]
    func keep(untold: [UntoldFinish])
    /// Everything of it, the account too.
    func forget()
}

/// Told what a play does, for the service the history is shared with.
/// Nothing of a play waits for it: a call returns at once.
public protocol PlayTelling: Sendable {
    func tell(_ moment: SharedMoment, of play: SharedPlay, at: Date)
}

/// The films and series somebody put aside to watch ("My List"), on
/// this device.
public protocol MyList: Sendable {
    /// The one added last first.
    func titles() -> [Title]
    func contains(_ titleID: String) -> Bool
    /// Puts it first; one that was already there moves up.
    func add(_ title: Title)
    func remove(_ titleID: String)
    func forgetAll()
    /// Each title with when it was put on, the one put on last first.
    func entries() -> [ListEntry]
    /// A title put on as of a moment, as another device put it on: it
    /// stands among the others by that moment. One that is here as late
    /// or later stays as it is.
    func put(_ entry: ListEntry)
}

/// The titles somebody asked to be told of ("Tell me when it is
/// here"), on this device: those still waited for, and those that came
/// and were not looked at yet.
public protocol WaitList: Sendable {
    /// Still waited for, the one asked for last first.
    func waiting() -> [Title]
    /// Came, and not looked at yet; the one that came last first.
    func arrived() -> [Title]
    func isWaiting(for titleID: String) -> Bool
    /// One that had come and is waited for again leaves the arrived.
    func wait(for title: Title)
    /// The asking taken back.
    func stopWaiting(for titleID: String)
    /// These came: each that was waited for moves to the arrived. It
    /// answers the ones that moved.
    @discardableResult
    func came(_ titleIDs: Set<String>) -> [Title]
    /// Somebody looked at it: it leaves the arrived.
    func seen(_ titleID: String)
    func forgetAll()
}

/// How somebody last had the page of their whole list, on this device.
public protocol ListArrangementStore: Sendable {
    /// `ListArrangement.standard` where nothing was chosen.
    func arrangement() -> ListArrangement
    func keep(_ arrangement: ListArrangement)
    func forget()
}

/// What somebody chose to hear and to read, per film or series, on this
/// device. A film is named by its id, an episode by its series'.
public protocol TrackChoices: Sendable {
    func choice(for titleID: String) -> TrackChoice?
    func keep(_ choice: TrackChoice, for titleID: String)
    func forgetAll()
    /// Each choice with when it was made.
    func kept() -> [KeptTrackChoice]
    /// What was chosen as of a moment, as another device chose it. What
    /// is here of the same title as late or later stays as it is.
    func take(_ kept: KeptTrackChoice)
    /// Everything chosen up to a moment goes: its people cleared what
    /// they chose, on another device.
    func forget(upTo moment: Date)
}

/// How somebody wants the subtitles drawn, on this device.
public protocol SubtitleLookStore: Sendable {
    /// `SubtitleLook.standard` where nothing was chosen.
    func look() -> SubtitleLook
    func keep(_ look: SubtitleLook)
    func forget()
}

/// Which subtitles somebody reads where nothing was chosen for a title,
/// on this device.
public protocol SubtitleLanguageStore: Sendable {
    /// `SubtitleLanguage.standard` where nothing was chosen.
    func language() -> SubtitleLanguage
    func keep(_ language: SubtitleLanguage)
    func forget()
}

/// Whether somebody has intros gone past by themselves, with no press,
/// on this device.
public protocol IntroSkippingStore: Sendable {
    /// False where nothing was chosen: an intro waits for a press.
    func skipsByItself() -> Bool
    func keep(_ skipsByItself: Bool)
    func forget()
}

/// Whether the app asks the TV set to follow each file's frame rate, on
/// this device: one answer for the Apple TV, whoever watches. The set
/// goes dark for some seconds each time it switches, so it is asked
/// only where somebody chose it.
public protocol TVMatchingStore: Sendable {
    /// False where nothing was chosen.
    func matches() -> Bool
    func keep(_ matches: Bool)
}

/// Whether the app asks, after a long sitting of episodes with nobody
/// at the remote, if anybody is still watching, on this device: one
/// answer for the Apple TV, whoever watches. Not asked until somebody
/// turns it on.
public protocol StillWatchingStore: Sendable {
    /// False where nothing was chosen.
    func asks() -> Bool
    func keep(_ asks: Bool)
}

/// Whether a film is played over mobile data without a question, on
/// this device: one answer for the device, whoever watches. The
/// question is put until somebody answers it with "Play", or turns
/// this on in the settings.
public protocol MobileDataStore: Sendable {
    /// False where nothing was chosen.
    func plays() -> Bool
    func keep(_ plays: Bool)
}

/// The way to the network the device has now, as its system says it.
public protocol NetworkPath: Sendable {
    /// True on what the system calls an expensive way: the device's own
    /// mobile data, or another phone's hotspot. Nothing else is asked:
    /// the app does not try to tell whether it is at home.
    func isExpensive() -> Bool
}

/// Whether the connection's numbers are shown, on this device: one
/// answer for the Apple TV, whoever watches.
public protocol ConnectionDetailsStore: Sendable {
    /// True where nothing was chosen.
    func shows() -> Bool
    func keep(_ shows: Bool)
}

/// Which keyboard the search is typed on, on this device: one answer
/// for the Apple TV, whoever watches.
public protocol SearchKeyboardStore: Sendable {
    /// `SearchKeyboard.standard` where nothing was chosen.
    func keyboard() -> SearchKeyboard
    func keep(_ keyboard: SearchKeyboard)
}

/// Which language the app speaks, on this device: one answer for the
/// Apple TV, whoever watches.
public protocol LanguageStore: Sendable {
    /// Nil where nobody chose: the app speaks the device's language
    /// then (`AppLanguage.ofDevice`).
    func language() -> AppLanguage?
    func keep(_ language: AppLanguage)
}

/// Who watches on this device, kept between launches.
public protocol ProfileStore: Sendable {
    /// Nil where nothing was ever kept: one profile, the household's.
    func load() -> ProfileRoster?
    func save(_ roster: ProfileRoster)
}

/// The profiles as a server keeps them: those of the home this device is
/// of, or of the guest whose device it is, the same on every device of
/// theirs. A profile made on one device is on the others.
public protocol ProfileKeeping: Sendable {
    /// What tells this server from another, and opens nothing: a device
    /// sends its own profiles up to a server once, and knows by this that
    /// it did.
    var server: String { get }
    /// The profiles the server has, the first kept first.
    func profiles() async throws -> [Profile]
    /// A profile made, or said anew. `ProfileRefusal` where the server
    /// keeps it for a reason a device has something to do about.
    func keep(_ profile: Profile) async throws
    /// A profile taken out. One that is not there is no failure.
    func remove(_ id: String) async throws
    /// Whether these are the profiles under a guest: this device is one
    /// the server's owner let somebody in with. A guest is told what the
    /// server keeps of them.
    func ofAGuest() async throws -> Bool
}

/// Why a server does not keep a profile, where the device goes on by
/// itself.
public enum ProfileRefusal: Error, Equatable, Sendable {
    /// Another profile there has the name: the two are one person.
    case taken
    /// The server has as many as it keeps.
    case full
}

/// What a device keeps of telling a server its profiles: to which server
/// its own went up, and what was changed here that the server was not
/// told yet.
public struct ProfileTelling: Equatable, Sendable {
    /// The server this device's own profiles were sent up to
    /// (`ProfileKeeping.server`); nil: none yet.
    public var sentTo: String?
    /// Profiles made or changed here, by their ids, that the server has
    /// not heard of.
    public var untoldKept: Set<String>
    /// Profiles removed here that the server has not heard of.
    public var untoldRemoved: Set<String>
    /// The server that said whose this device is; nil: none was asked yet.
    public var standingOf: String?
    /// What it said: this device is a guest's.
    public var isAGuests: Bool
    /// Whoever uses this device was told what that server keeps of a
    /// guest, in the sentence that stands now (`sentence`).
    public var guestWasTold: Bool

    /// Which sentence a guest is told. It grows with what a server keeps
    /// (1: the names of their profiles; 2: and where their films and
    /// episodes stand; 3: and a list of their plays, each with its device;
    /// 4: and what is on their list, and the sound and the subtitles they
    /// chose), and a guest who read an earlier one reads the one that
    /// stands.
    public static let sentence = 4

    public init(sentTo: String? = nil, untoldKept: Set<String> = [], untoldRemoved: Set<String> = [],
                standingOf: String? = nil, isAGuests: Bool = false, guestWasTold: Bool = false) {
        self.sentTo = sentTo
        self.untoldKept = untoldKept
        self.untoldRemoved = untoldRemoved
        self.standingOf = standingOf
        self.isAGuests = isAGuests
        self.guestWasTold = guestWasTold
    }
}

public protocol ProfileTellingStore: Sendable {
    func load() -> ProfileTelling
    func save(_ telling: ProfileTelling)
}

/// What the device remembers for each profile. The same profile always
/// gets the same history, the same list and the same choices back.
public protocol ProfileMemory: Sendable {
    func history(of profile: Profile) -> any WatchHistory
    func myList(of profile: Profile) -> any MyList
    func waitList(of profile: Profile) -> any WaitList
    func listArrangement(of profile: Profile) -> any ListArrangementStore
    func trackChoices(of profile: Profile) -> any TrackChoices
    func subtitleLook(of profile: Profile) -> any SubtitleLookStore
    func subtitleLanguage(of profile: Profile) -> any SubtitleLanguageStore
    func introSkipping(of profile: Profile) -> any IntroSkippingStore
    func sharing(of profile: Profile) -> any SharingKeep
    /// What is kept of telling a server where its films and episodes stand.
    func standingTelling(of profile: Profile) -> any StandingTellingStore
    /// What is kept of telling a server its list.
    func listTelling(of profile: Profile) -> any ListTellingStore
    /// What is kept of telling a server what it chose.
    func choiceTelling(of profile: Profile) -> any ChoiceTellingStore
    /// Everything kept for it, when the profile is removed.
    func forget(_ profile: Profile)
    /// What is remembered for `profile` is, from now on, remembered for
    /// the profile with this id: the two were one person, known to a
    /// server by the other id. Nothing is remembered for that id yet.
    func adopt(_ id: String, for profile: Profile)
}

/// What the app found and did, in counts and titles, for a run nobody
/// watches (`devicectl … --console`). Never a URL.
public protocol EventLog: Sendable {
    func note(_ text: String)
}
