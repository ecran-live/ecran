import Domain
import Foundation

/// An engine that plays nothing: it remembers its orders, and the test
/// says what "happened" through `send`.
public final class FakePlaybackEngine: PlaybackEngine, @unchecked Sendable {
    public enum Order: Equatable, Sendable {
        case start(PlaybackRequest, at: Double?)
        case holdPicture
        case openPicture
        case setPaused(Bool)
        case seek(by: Double)
        case seekTo(Double)
        case select(MediaTrack.Kind, track: Int?)
        case draw(SubtitleLook)
        case liftSubtitles(Bool)
        case sound(Sound)
        case keepReady(PlaybackRequest?)
        case renewPicture
        case goOn(PlaybackRequest)
        case stop
        /// `stop(keepingFile: true)`.
        case stopKeepingFile
    }

    private let lock = NSLock()
    private var kept: [Order] = []
    private var continuation: AsyncStream<TimedEngineEvent>.Continuation?
    private var askedPictures: [Double] = []
    private var pictures: (@Sendable (Double) -> ScenePicture?)?

    public init() {}

    /// The places a picture was asked for, in the order asked.
    public var picturesAsked: [Double] {
        lock.withLock { askedPictures }
    }

    /// What the file's picture is at a place, from now on; without it
    /// the engine has none anywhere.
    public func picturing(_ pictures: @escaping @Sendable (Double) -> ScenePicture?) {
        lock.withLock { self.pictures = pictures }
    }

    public func picture(near seconds: Double) async -> ScenePicture? {
        let pictures = lock.withLock {
            askedPictures.append(seconds)
            return self.pictures
        }
        return pictures?(seconds)
    }

    public var orders: [Order] {
        lock.withLock { kept }
    }

    public func start(_ request: PlaybackRequest, at position: Double?) -> AsyncStream<TimedEngineEvent> {
        let (stream, continuation) = AsyncStream<TimedEngineEvent>.makeStream()
        lock.withLock {
            kept.append(.start(request, at: position))
            self.continuation = continuation
        }
        return stream
    }

    public func holdPicture() {
        lock.withLock { kept.append(.holdPicture) }
    }

    public func openPicture() {
        lock.withLock { kept.append(.openPicture) }
    }

    public func setPaused(_ paused: Bool) {
        lock.withLock { kept.append(.setPaused(paused)) }
    }

    public func seek(by seconds: Double) {
        lock.withLock { kept.append(.seek(by: seconds)) }
    }

    public func renewPicture() {
        lock.withLock { kept.append(.renewPicture) }
    }

    public func goOn(as request: PlaybackRequest) {
        lock.withLock { kept.append(.goOn(request)) }
    }

    public func seek(to seconds: Double) {
        lock.withLock { kept.append(.seekTo(seconds)) }
    }

    public func select(_ kind: MediaTrack.Kind, track id: Int?) {
        lock.withLock { kept.append(.select(kind, track: id)) }
    }

    public func draw(subtitles look: SubtitleLook) {
        lock.withLock { kept.append(.draw(look)) }
    }

    public func liftSubtitles(_ lifted: Bool) {
        lock.withLock { kept.append(.liftSubtitles(lifted)) }
    }

    public func play(at sound: Sound) {
        lock.withLock { kept.append(.sound(sound)) }
    }

    public func keepReady(_ request: PlaybackRequest?) {
        lock.withLock { kept.append(.keepReady(request)) }
    }

    public func stop(keepingFile: Bool) {
        lock.withLock { kept.append(keepingFile ? .stopKeepingFile : .stop) }
        continuation?.finish()
    }

    /// Through the stream, as a real engine reports.
    public func send(_ event: EngineEvent, at: Date) {
        lock.withLock { continuation }?.yield(TimedEngineEvent(at: at, event))
    }
}

/// The system, as a list of what it was told.
@MainActor
public final class FakePlaybackHost: PlaybackHost {
    public struct Update: Equatable, Sendable {
        public let holding: Bool
        public let position: Double
        public let duration: Double
    }

    public private(set) var title: String?
    public private(set) var updates: [Update] = []
    public private(set) var ended = false
    private var onEvent: (@MainActor (SystemEvent) -> Void)?

    public init() {}

    public func begin(title: String, onEvent: @escaping @MainActor (SystemEvent) -> Void) {
        self.title = title
        self.onEvent = onEvent
    }

    public func update(holding: Bool, position: Double, duration: Double) {
        updates.append(Update(holding: holding, position: position, duration: duration))
    }

    public func end() {
        ended = true
    }

    /// The system sends something of its own.
    public func send(_ event: SystemEvent) {
        onEvent?(event)
    }
}

/// The TV set, as a list of what it was asked.
@MainActor
public final class FakeDisplay: DisplayMatching {
    public var standing: DisplayStanding
    public private(set) var asked: [DisplayRequest] = []
    /// One entry for each time a play gave the set back: whether another followed.
    public private(set) var released: [Bool] = []
    private let answering: DisplayAnswer?
    private var waiting: CheckedContinuation<DisplayAnswer, Never>?

    /// `answering` nil: it answers nothing until `answer(_:)`, as a set
    /// that is in the middle of its switch.
    public init(isAllowed: Bool = true, answering: DisplayAnswer? = .noSwitch) {
        self.standing = DisplayStanding(permission: isAllowed ? .allowed : .off)
        self.answering = answering
    }

    /// A set seen as the app found its screen: off, or no window.
    public init(standing: DisplayStanding) {
        self.standing = standing
        self.answering = .noSwitch
    }

    public func match(_ request: DisplayRequest) async -> DisplayAnswer {
        asked.append(request)
        if let answering { return answering }
        return await withCheckedContinuation { waiting = $0 }
    }

    public func release(anotherFollows: Bool) {
        released.append(anotherFollows)
    }

    /// The set has switched.
    public func answer(_ answer: DisplayAnswer) {
        waiting?.resume(returning: answer)
        waiting = nil
    }
}

/// The tap as a list of what the server would have been told.
public final class FakePlaybackTap: PlaybackTap, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [PlaybackRequest] = []
    private let failure: Failure?

    public init(failing failure: Failure? = nil) {
        self.failure = failure
    }

    public var told: [PlaybackRequest] {
        lock.withLock { kept }
    }

    public func started(_ request: PlaybackRequest) async throws {
        lock.withLock { kept.append(request) }
        if let failure { throw failure }
    }
}

/// What was chosen to hear and to read, in memory, each with when.
public final class MemoryTrackChoices: TrackChoices, @unchecked Sendable {
    private let lock = NSLock()
    private var chosen: [String: KeptTrackChoice]
    private let now: @Sendable () -> Date

    public init(_ kept: [String: TrackChoice] = [:], now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
        let moment = now()
        chosen = kept.reduce(into: [:]) { $0[$1.key] = KeptTrackChoice(titleID: $1.key, choice: $1.value, at: moment) }
    }

    public func choice(for titleID: String) -> TrackChoice? {
        lock.withLock { chosen[titleID]?.choice }
    }

    public func keep(_ choice: TrackChoice, for titleID: String) {
        lock.withLock { chosen[titleID] = KeptTrackChoice(titleID: titleID, choice: choice, at: now()) }
    }

    public func forgetAll() {
        lock.withLock { chosen = [:] }
    }

    public func kept() -> [KeptTrackChoice] {
        lock.withLock { Array(chosen.values) }
    }

    public func take(_ taken: KeptTrackChoice) {
        lock.withLock {
            if let here = chosen[taken.titleID], here.at >= taken.at { return }
            chosen[taken.titleID] = taken
        }
    }

    public func forget(upTo moment: Date) {
        lock.withLock { chosen = chosen.filter { $0.value.at > moment } }
    }
}

/// The watch history in memory.
public final class MemoryWatchHistory: WatchHistory, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [WatchEntry]

    public init(_ kept: [WatchEntry] = []) {
        self.kept = kept.sorted { $0.at > $1.at }
    }

    public func entries() -> [WatchEntry] {
        lock.withLock { kept }
    }

    public func entry(of playable: Playable) -> WatchEntry? {
        lock.withLock { kept.first { $0.playable == playable } }
    }

    public func record(_ entry: WatchEntry) {
        lock.withLock {
            kept.removeAll { $0.playable == entry.playable }
            kept.insert(entry, at: 0)
            kept.sort { $0.at > $1.at }
        }
    }

    public func forget(_ playable: Playable) {
        lock.withLock { kept.removeAll { $0.playable == playable } }
    }

    public func forgetAll() {
        lock.withLock { kept = [] }
    }

    /// Where a new play of it would begin.
    public func position(of playable: Playable) -> Double? {
        entry(of: playable)?.resumePosition
    }
}

/// "My List" in memory, each title with when it was put on.
public final class MemoryMyList: MyList, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [ListEntry]
    private let now: @Sendable () -> Date

    /// The first of `kept` is the one put on last, the others a second
    /// apart before it.
    public init(_ kept: [Title] = [], now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
        let moment = now()
        self.kept = kept.enumerated().map { ListEntry(title: $1, at: moment.addingTimeInterval(-Double($0))) }
    }

    public func titles() -> [Title] {
        lock.withLock { kept.map(\.title) }
    }

    public func entries() -> [ListEntry] {
        lock.withLock { kept }
    }

    public func contains(_ titleID: String) -> Bool {
        lock.withLock { kept.contains { $0.title.id == titleID } }
    }

    public func add(_ title: Title) {
        lock.withLock {
            kept.removeAll { $0.title.id == title.id }
            kept.insert(ListEntry(title: title, at: max(now(), kept.first.map { $0.at.addingTimeInterval(0.001) } ?? .distantPast)), at: 0)
        }
    }

    public func put(_ entry: ListEntry) {
        lock.withLock {
            if let here = kept.first(where: { $0.title.id == entry.title.id }), here.at >= entry.at { return }
            kept.removeAll { $0.title.id == entry.title.id }
            kept.append(entry)
            kept = kept.enumerated().sorted { a, b in a.element.at != b.element.at ? a.element.at > b.element.at : a.offset < b.offset }.map(\.element)
        }
    }

    public func remove(_ titleID: String) {
        lock.withLock { kept.removeAll { $0.title.id == titleID } }
    }

    public func forgetAll() {
        lock.withLock { kept = [] }
    }
}

/// The titles waited for, and those that came, in memory.
public final class MemoryWaitList: WaitList, @unchecked Sendable {
    private let lock = NSLock()
    private var stillWaited: [Title]
    private var cameAlready: [Title]

    public init(waiting: [Title] = [], arrived: [Title] = []) {
        stillWaited = waiting
        cameAlready = arrived
    }

    public func waiting() -> [Title] {
        lock.withLock { stillWaited }
    }

    public func arrived() -> [Title] {
        lock.withLock { cameAlready }
    }

    public func isWaiting(for titleID: String) -> Bool {
        lock.withLock { stillWaited.contains { $0.id == titleID } }
    }

    public func wait(for title: Title) {
        lock.withLock {
            stillWaited.removeAll { $0.id == title.id }
            stillWaited.insert(title, at: 0)
            cameAlready.removeAll { $0.id == title.id }
        }
    }

    public func stopWaiting(for titleID: String) {
        lock.withLock { stillWaited.removeAll { $0.id == titleID } }
    }

    @discardableResult
    public func came(_ titleIDs: Set<String>) -> [Title] {
        lock.withLock {
            let came = stillWaited.filter { titleIDs.contains($0.id) }
            stillWaited.removeAll { titleIDs.contains($0.id) }
            cameAlready = came + cameAlready.filter { !titleIDs.contains($0.id) }
            return came
        }
    }

    public func seen(_ titleID: String) {
        lock.withLock { cameAlready.removeAll { $0.id == titleID } }
    }

    public func forgetAll() {
        lock.withLock {
            stillWaited = []
            cameAlready = []
        }
    }
}

/// Keeps who watches in memory, and counts the times it was written.
public final class MemoryProfileStore: ProfileStore, @unchecked Sendable {
    private let lock = NSLock()
    private var roster: ProfileRoster?
    private var writes = 0

    public init(_ roster: ProfileRoster? = nil) {
        self.roster = roster
    }

    public var kept: ProfileRoster? {
        lock.withLock { roster }
    }

    public var saves: Int {
        lock.withLock { writes }
    }

    public func load() -> ProfileRoster? {
        lock.withLock { roster }
    }

    public func save(_ roster: ProfileRoster) {
        lock.withLock {
            self.roster = roster
            writes += 1
        }
    }
}

/// How the subtitles are drawn, in memory.
/// The sound's level, kept in memory.
public final class MemorySound: SoundStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Sound

    public init(_ sound: Sound = .standard) { kept = sound }

    public func sound() -> Sound { lock.withLock { kept } }
    public func keep(_ sound: Sound) { lock.withLock { kept = sound } }
}

public final class MemorySubtitleLook: SubtitleLookStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: SubtitleLook?

    public init(_ kept: SubtitleLook? = nil) {
        self.kept = kept
    }

    public func look() -> SubtitleLook {
        lock.withLock { kept ?? .standard }
    }

    public func keep(_ look: SubtitleLook) {
        lock.withLock { kept = look }
    }

    public func forget() {
        lock.withLock { kept = nil }
    }
}

/// Which subtitles somebody reads, in memory.
public final class MemorySubtitleLanguage: SubtitleLanguageStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: SubtitleLanguage?

    public init(_ kept: SubtitleLanguage? = nil) {
        self.kept = kept
    }

    public func language() -> SubtitleLanguage {
        lock.withLock { kept ?? .standard }
    }

    public func keep(_ language: SubtitleLanguage) {
        lock.withLock { kept = language }
    }

    public func forget() {
        lock.withLock { kept = nil }
    }
}

/// Whether intros are gone past by themselves, in memory.
public final class MemoryIntroSkipping: IntroSkippingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Bool?

    public init(_ kept: Bool? = nil) {
        self.kept = kept
    }

    public func skipsByItself() -> Bool {
        lock.withLock { kept ?? false }
    }

    public func keep(_ skipsByItself: Bool) {
        lock.withLock { kept = skipsByItself }
    }

    public func forget() {
        lock.withLock { kept = nil }
    }
}

/// What the server knows of a file's intro and recap, as a closure
/// answers each asking; it counts the askings.
public final class FakeSkipSource: SkipSource, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [PlaybackRequest] = []
    private let onTimes: @Sendable (Int) async throws -> SkipTimes?

    /// `onTimes`: given which asking this is, from 1.
    public init(onTimes: @escaping @Sendable (Int) async throws -> SkipTimes? = { _ in nil }) {
        self.onTimes = onTimes
    }

    public var asked: [PlaybackRequest] {
        lock.withLock { kept }
    }

    public func times(for request: PlaybackRequest) async throws -> SkipTimes? {
        let number = lock.withLock {
            kept.append(request)
            return kept.count
        }
        return try await onTimes(number)
    }
}

/// Whether the TV set is asked to follow each file, in memory.
public final class MemoryTVMatching: TVMatchingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Bool?

    public init(_ kept: Bool? = nil) {
        self.kept = kept
    }

    public func matches() -> Bool {
        lock.withLock { kept ?? false }
    }

    public func keep(_ matches: Bool) {
        lock.withLock { kept = matches }
    }
}

/// Whether the connection's numbers are shown, in memory.
public final class MemoryConnectionDetails: ConnectionDetailsStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Bool?

    public init(_ kept: Bool? = nil) {
        self.kept = kept
    }

    public func shows() -> Bool {
        lock.withLock { kept ?? true }
    }

    public func keep(_ shows: Bool) {
        lock.withLock { kept = shows }
    }
}

/// Which language the app speaks, in memory.
public final class MemoryLanguage: LanguageStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: AppLanguage?

    public init(_ kept: AppLanguage? = nil) {
        self.kept = kept
    }

    public func language() -> AppLanguage? {
        lock.withLock { kept }
    }

    public func keep(_ language: AppLanguage) {
        lock.withLock { kept = language }
    }
}

/// Which keyboard the search is typed on, in memory.
public final class MemorySearchKeyboard: SearchKeyboardStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: SearchKeyboard?

    public init(_ kept: SearchKeyboard? = nil) {
        self.kept = kept
    }

    public func keyboard() -> SearchKeyboard {
        lock.withLock { kept ?? .standard }
    }

    public func keep(_ keyboard: SearchKeyboard) {
        lock.withLock { kept = keyboard }
    }
}

/// How the page of the list was left, in memory.
public final class MemoryListArrangement: ListArrangementStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: ListArrangement?

    public init(_ kept: ListArrangement? = nil) {
        self.kept = kept
    }

    public func arrangement() -> ListArrangement {
        lock.withLock { kept ?? .standard }
    }

    public func keep(_ arrangement: ListArrangement) {
        lock.withLock { kept = arrangement }
    }

    public func forget() {
        lock.withLock { kept = nil }
    }
}

/// A history, a list and a set of track choices per profile, in memory.
public final class MemoryProfileMemory: ProfileMemory, @unchecked Sendable {
    private let lock = NSLock()
    private var histories: [String: MemoryWatchHistory] = [:]
    private var choices: [String: MemoryTrackChoices] = [:]
    private var looks: [String: MemorySubtitleLook] = [:]
    private var languages: [String: MemorySubtitleLanguage] = [:]
    private var skipping: [String: MemoryIntroSkipping] = [:]
    private var lists: [String: MemoryMyList] = [:]
    private var waits: [String: MemoryWaitList] = [:]
    private var arrangements: [String: MemoryListArrangement] = [:]
    private var sharings: [String: MemorySharingKeep] = [:]
    private var tellings: [String: MemoryStandingTelling] = [:]
    private var listTellings: [String: MemoryListTelling] = [:]
    private var choiceTellings: [String: MemoryChoiceTelling] = [:]
    private var gone: [String] = []
    private var taken: [String] = []

    public init() {}

    /// The ids of the profiles that were forgotten, in order.
    public var forgotten: [String] {
        lock.withLock { gone }
    }

    public func history(of profile: Profile) -> any WatchHistory {
        lock.withLock {
            let history = histories[profile.id] ?? MemoryWatchHistory()
            histories[profile.id] = history
            return history
        }
    }

    public func trackChoices(of profile: Profile) -> any TrackChoices {
        lock.withLock {
            let chosen = choices[profile.id] ?? MemoryTrackChoices()
            choices[profile.id] = chosen
            return chosen
        }
    }

    public func myList(of profile: Profile) -> any MyList {
        lock.withLock {
            let list = lists[profile.id] ?? MemoryMyList()
            lists[profile.id] = list
            return list
        }
    }

    public func waitList(of profile: Profile) -> any WaitList {
        lock.withLock {
            let list = waits[profile.id] ?? MemoryWaitList()
            waits[profile.id] = list
            return list
        }
    }

    public func listArrangement(of profile: Profile) -> any ListArrangementStore {
        lock.withLock {
            let arrangement = arrangements[profile.id] ?? MemoryListArrangement()
            arrangements[profile.id] = arrangement
            return arrangement
        }
    }

    public func subtitleLook(of profile: Profile) -> any SubtitleLookStore {
        lock.withLock {
            let look = looks[profile.id] ?? MemorySubtitleLook()
            looks[profile.id] = look
            return look
        }
    }

    public func subtitleLanguage(of profile: Profile) -> any SubtitleLanguageStore {
        lock.withLock {
            let language = languages[profile.id] ?? MemorySubtitleLanguage()
            languages[profile.id] = language
            return language
        }
    }

    public func introSkipping(of profile: Profile) -> any IntroSkippingStore {
        lock.withLock {
            let kept = skipping[profile.id] ?? MemoryIntroSkipping()
            skipping[profile.id] = kept
            return kept
        }
    }

    public func sharing(of profile: Profile) -> any SharingKeep {
        lock.withLock {
            let kept = sharings[profile.id] ?? MemorySharingKeep()
            sharings[profile.id] = kept
            return kept
        }
    }

    public func standingTelling(of profile: Profile) -> any StandingTellingStore {
        lock.withLock {
            let kept = tellings[profile.id] ?? MemoryStandingTelling()
            tellings[profile.id] = kept
            return kept
        }
    }

    public func listTelling(of profile: Profile) -> any ListTellingStore {
        lock.withLock {
            let kept = listTellings[profile.id] ?? MemoryListTelling()
            listTellings[profile.id] = kept
            return kept
        }
    }

    public func choiceTelling(of profile: Profile) -> any ChoiceTellingStore {
        lock.withLock {
            let kept = choiceTellings[profile.id] ?? MemoryChoiceTelling()
            choiceTellings[profile.id] = kept
            return kept
        }
    }

    public func forget(_ profile: Profile) {
        lock.withLock {
            sharings[profile.id] = nil
            tellings[profile.id] = nil
            listTellings[profile.id] = nil
            choiceTellings[profile.id] = nil
            histories[profile.id] = nil
            choices[profile.id] = nil
            looks[profile.id] = nil
            languages[profile.id] = nil
            skipping[profile.id] = nil
            lists[profile.id] = nil
            waits[profile.id] = nil
            arrangements[profile.id] = nil
            gone.append(profile.id)
        }
    }

    /// The ids that were adopted, each with the id it was adopted for.
    public var adopted: [String] {
        lock.withLock { taken }
    }

    public func adopt(_ id: String, for profile: Profile) {
        lock.withLock {
            taken.append("\(profile.id)>\(id)")
            sharings[id] = sharings.removeValue(forKey: profile.id)
            tellings[id] = tellings.removeValue(forKey: profile.id)
            listTellings[id] = listTellings.removeValue(forKey: profile.id)
            choiceTellings[id] = choiceTellings.removeValue(forKey: profile.id)
            histories[id] = histories.removeValue(forKey: profile.id)
            choices[id] = choices.removeValue(forKey: profile.id)
            looks[id] = looks.removeValue(forKey: profile.id)
            languages[id] = languages.removeValue(forKey: profile.id)
            skipping[id] = skipping.removeValue(forKey: profile.id)
            lists[id] = lists.removeValue(forKey: profile.id)
            waits[id] = waits.removeValue(forKey: profile.id)
            arrangements[id] = arrangements.removeValue(forKey: profile.id)
        }
    }
}

/// What is remembered of the titles' pictures, in memory.
public final class MemoryPictures: PictureMemory, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String: RememberedPicture]

    public init(_ kept: [String: RememberedPicture] = [:]) {
        self.kept = kept
    }

    public func picture(of titleID: String) -> RememberedPicture? {
        lock.withLock { kept[titleID] }
    }

    public func remember(_ picture: RememberedPicture, of titleID: String) {
        lock.withLock { kept[titleID] = picture }
    }
}

/// Whether anybody is asked if they are still watching, in memory.
public final class MemoryStillWatching: StillWatchingStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Bool?

    public init(_ kept: Bool? = nil) {
        self.kept = kept
    }

    public func asks() -> Bool {
        lock.withLock { kept ?? false }
    }

    public func keep(_ asks: Bool) {
        lock.withLock { kept = asks }
    }
}

public final class MemoryMobileData: MobileDataStore, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Bool?

    public init(_ kept: Bool? = nil) {
        self.kept = kept
    }

    public func plays() -> Bool {
        lock.withLock { kept ?? false }
    }

    public func keep(_ plays: Bool) {
        lock.withLock { kept = plays }
    }
}

/// A way to the network that is what a test says it is.
public final class FakeNetworkPath: NetworkPath, @unchecked Sendable {
    private let lock = NSLock()
    private var expensive: Bool

    public init(expensive: Bool) {
        self.expensive = expensive
    }

    public func isExpensive() -> Bool {
        lock.withLock { expensive }
    }

    public func become(expensive: Bool) {
        lock.withLock { self.expensive = expensive }
    }
}
