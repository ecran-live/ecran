import Domain
import Foundation
import Observation
import Phrasebook
import Releases

/// A newer version of the app itself, on a device whose app installs its
/// own: what is asked of the update feed and when, what is fetched and
/// kept, and what the installer is handed. It decides by the rules of
/// `Updates`, `UpdateFeed` and `Install`, reaches everything through
/// their ports, and installs nothing itself.
///
/// **The feed is asked by the app itself, and is told nothing of it**:
/// once a day, and on "Ask now" a minute apart at the least. Nothing of
/// an answer is read before its signature holds, and nothing is kept of
/// one that does not.
///
/// **A file is the project's by its line of the signed list alone**: it
/// is fetched from the feed's host, and kept under its name only once
/// its size and its SHA-256 are the line's. The installer holds it all
/// again, and trusts nothing this says.
///
/// **What is chosen here is the device's own**: told to no server, and
/// following no person.
@MainActor
@Observable
public final class UpdatesModel {
    /// How the app stands with a newer version of itself.
    public private(set) var updates: Updates
    /// How the app stands where it is, as its installer finds it; nothing
    /// until the installer answered, and where it did not.
    public private(set) var here: Install.Here?
    /// The installer was asked, and answered or did not.
    public private(set) var hasBegun = false
    public private(set) var choice: UpdateChoice
    public private(set) var isAsking = false
    /// The last ask of the feed that ended, and why it learnt nothing
    /// where it did not.
    public private(set) var asked: UpdateAsk?
    public private(set) var notHeard: NotHeard?
    /// The version whose file comes now, and why the last fetch kept
    /// nothing.
    public private(set) var fetching: ReleaseVersion?
    public private(set) var notFetched: NotFetched?
    /// How the last press to install ended, where it installed nothing;
    /// and that one handed the newer version over, so the app ends.
    public private(set) var notInstalled: InstallAnswer?
    public private(set) var isInstalling = false
    /// The version a quit was to install, while the app is still an older
    /// one: it is not tried at a quit again.
    public private(set) var quit: QuitInstall?

    private let feed: any UpdateFeedAsking
    private let images: any UpdateImages
    private let keeping: any UpdateKeeping
    private let installer: any InstallerReaching
    private let log: any EventLog
    private let phrases: Phrases
    /// The keys a list is held to: the project's own.
    private let keys: [ReleaseKey]
    private let now: @MainActor () -> Date
    /// Whether something plays: a newer version is not installed under it.
    private let plays: @MainActor () -> Bool
    /// Ends the app, once a press handed the newer version over.
    private let quits: @MainActor () -> Void

    /// The newest list of each kind that was held, and what the feed gave
    /// of it as it came: the installer is handed that.
    @ObservationIgnored private var held: [UpdateChannel: HeldRelease] = [:]
    @ObservationIgnored private var answers: [UpdateChannel: Data] = [:]
    /// When the last ask began since the app started, and from when one is
    /// wanted before its time.
    @ObservationIgnored private var began: Date?
    @ObservationIgnored private var wanted: Date?
    /// The version whose file a press asked for, and when a file is next
    /// fetched by itself.
    @ObservationIgnored private var pressed: ReleaseVersion?
    @ObservationIgnored private var fetchNext: Date?
    /// The last line written to the log, so that each is written once.
    @ObservationIgnored private var logged = ""

    /// `own`: the version that runs, none where the build is no release.
    /// `keys` are the project's own wherever an app makes this: the
    /// installer holds what it is handed to those, whatever is said here.
    public init(own: ReleaseVersion, feed: any UpdateFeedAsking, images: any UpdateImages, keeping: any UpdateKeeping,
                installer: any InstallerReaching, log: any EventLog, phrases: @escaping Phrases = { .english },
                keys: [ReleaseKey] = ReleaseKeys.projects,
                now: @escaping @MainActor () -> Date = { Date() }, plays: @escaping @MainActor () -> Bool = { false },
                quits: @escaping @MainActor () -> Void = {}) {
        self.feed = feed
        self.images = images
        self.keeping = keeping
        self.installer = installer
        self.log = log
        self.phrases = phrases
        self.keys = keys
        self.now = now
        self.plays = plays
        self.quits = quits
        let choice = keeping.choice() ?? .first(for: own)
        self.choice = choice
        updates = Updates(own: own, check: choice.check, channel: choice.channel)
    }

    // MARK: what is so

    /// Whether the feed is asked: the app is a release that somebody
    /// signed, the installer said so, and somebody wants to hear.
    public var asks: Bool {
        updates.asks && (here == .installs || here == .tells)
    }

    /// Whether the version that is ready may be installed now, on a press:
    /// nothing plays, and none was handed over already.
    public var canInstall: Bool {
        here == .installs && updates.isReady && !isInstalling && !plays()
    }

    /// Whether a press fetches the file now: there is one to fetch, which
    /// is only where the installer installs here, and none comes.
    public var canFetch: Bool {
        updates.toFetch != nil && fetching == nil
    }

    /// Whether "Ask now" asks: not while an ask is on its way.
    public var canAskNow: Bool { asks && !isAsking }

    // MARK: the beginning

    /// Asks the installer how the app stands where it is, and reads what
    /// was kept: the lists that were held, each held to its signature
    /// again, and the file of the version that is told of, by its bytes
    /// as they stand now. Anything else that is kept goes: the file of a
    /// version this app now is.
    public func begin() async {
        guard !hasBegun else { return }
        here = await installer.here()
        hasBegun = true
        asked = keeping.asked()
        for kind in UpdateChannel.allCases {
            guard let answer = keeping.answer(of: kind), let release = try? UpdateFeed.read(answer, of: kind, by: keys) else {
                keeping.keep(nil, of: kind)
                continue
            }
            held[kind] = HeldRelease(release, installed: Install.image(of: release.version))
            answers[kind] = answer
        }
        updates.installs = here == .installs
        hear()
        // A version that a quit was to install and that runs now was
        // installed: nothing is left to say of it.
        if let tried = keeping.quit() {
            if tried.version.isAfter(updates.own) { quit = tried } else { keeping.keep(nil as QuitInstall?) }
        }
        if let version = updates.toFetch, let file = updates.file, let kept = images.kept(file.name),
           file.holds(size: kept.size, sha256: kept.sha256) {
            updates.fetched = version
            note("updates: version \(version) is fetched, and can be installed; this one is \(updates.own)")
        } else {
            images.empty()
        }
        switch here {
        case .installs: break
        case .tells: log.note("updates: a newer version is told of and not installed here: the app cannot be replaced where it is")
        case .nothing: log.note("updates: this build is no release, or nobody signed it: the update feed is not asked")
        case nil: log.note("updates: the installer did not answer: the update feed is not asked")
        }
    }

    /// What is made of the lists that are held.
    private func hear() {
        updates.check = choice.check
        updates.channel = choice.channel
        updates = updates.hearing(stable: held[.stable] ?? .none, beta: held[.beta] ?? .none)
    }

    // MARK: the clock

    /// Asks the feed where the time for it has come, and fetches the file
    /// of the version that is told of where it is not kept yet. The app
    /// calls it as it starts, every minute after, and when it comes to
    /// the front.
    public func tick() async {
        guard hasBegun else { return }
        await ask()
        await fetch()
    }

    /// Has the feed asked now, where the last ask began a minute ago or
    /// longer; a press before that asks nobody.
    public func askNow() async {
        guard canAskNow else { return }
        wanted = now()
        await tick()
    }

    private func ask() async {
        guard asks, !isAsking, UpdateFeed.isDue(at: now(), asked: asked, began: began, wanted: wanted) else { return }
        isAsking = true
        began = now()
        wanted = nil
        var kinds: [UpdateChannel] = [.stable]
        if updates.asksBeta { kinds.append(.beta) }
        var why: NotHeard?
        for kind in kinds {
            do throws(NotHeard) {
                let answer = try await feed.list(of: kind)
                let given = try answer.map { answer throws(NotHeard) in try UpdateFeed.read(answer, of: kind, by: keys) }
                let taken = try UpdateFeed.taking(given, over: held[kind] ?? .none) { Install.image(of: $0) }
                if let answer, taken != held[kind] || answers[kind] != answer {
                    // Kept once it is held, and never before.
                    keeping.keep(answer, of: kind)
                    answers[kind] = answer
                }
                held[kind] = taken
            } catch {
                if why == nil { why = error }
            }
        }
        isAsking = false
        let ended = UpdateAsk(at: now(), heard: why == nil)
        asked = ended
        keeping.keep(ended)
        notHeard = why
        hear()
        // A file that is kept and is no longer the one to be had goes: a
        // newer release took its place.
        if !updates.fetched.isNone, !updates.isReady { clear() }
        // The betas were chosen while this ask was on its way: the beta's
        // list is asked for as soon as two asks may be.
        if updates.asksBeta, kinds.count == 1 { wanted = now() }
        note(line(why))
    }

    /// What the log says of where the app stands.
    private func line(_ why: NotHeard?) -> String {
        if updates.isUnsafe { return "updates: version \(updates.mends) is out, a security fix; this one is \(updates.own)" }
        if updates.tells { return "updates: version \(updates.newest) is out; this one is \(updates.own)" }
        if let why { return "updates: the update feed was asked and nothing was learnt: \(why.rawValue)" }
        return ""
    }

    /// Writes a line once: the same again is not written until another was.
    private func note(_ line: String) {
        if line != logged, !line.isEmpty { log.note(line) }
        logged = line
    }

    // MARK: the file

    /// Has the file of the version that is told of fetched now: a press,
    /// where it is not fetched by itself or a fetch kept nothing.
    public func fetchNow() async {
        guard canFetch else { return }
        pressed = updates.toFetch
        await fetch()
    }

    private func fetch() async {
        guard fetching == nil, let version = updates.toFetch, let file = updates.file else { return }
        let byItself = choice.fetches && (fetchNext.map { now() >= $0 } ?? true)
        guard byItself || pressed == version else { return }
        fetching = version
        pressed = nil
        notFetched = nil
        let why = await have(file, of: version)
        fetching = nil
        if let why {
            notFetched = why
            fetchNext = now().addingTimeInterval(UpdateFeed.fileAgain)
            note("updates: version \(version) could not be fetched: \(why.rawValue)")
        } else if updates.toFetch != version || updates.file != file {
            // What is to be had changed while this one came.
            clear()
        } else {
            updates.fetched = version
            note("updates: version \(version) is fetched, and can be installed; this one is \(updates.own)")
        }
    }

    /// Fetches a file, holds it and keeps it: under its name only once its
    /// size and its SHA-256 are those of its line of the signed list.
    /// Where it came from proves nothing of it.
    private func have(_ file: ReleaseFile, of version: ReleaseVersion) async -> NotFetched? {
        guard file.size <= UpdateFeed.fileMost else { return .tooLarge }
        guard let coming = try? images.begin() else { return .notKept }
        do throws(NotFetched) {
            try await feed.file(file, of: version) { try coming.write($0) }
        } catch {
            images.empty()
            return error
        }
        guard let came = try? coming.end() else {
            images.empty()
            return .notKept
        }
        guard file.holds(size: came.size, sha256: came.sha256) else {
            images.empty()
            return .notTheFile
        }
        guard (try? coming.keep(as: file.name)) != nil else {
            images.empty()
            return .notKept
        }
        return nil
    }

    /// Takes the kept file away.
    private func clear() {
        updates.fetched = .none
        images.empty()
    }

    // MARK: the choices

    /// Keeps what was chosen. A channel that changed, or an asking that
    /// was off, has the feed asked as soon as two asks may be; a file
    /// that is kept goes where it is no longer the one to be had, or the
    /// fetching by itself was switched off.
    public func choose(_ chosen: UpdateChoice) async {
        guard chosen != choice else { return }
        let asked = asks && choice.channel == chosen.channel
        let switchedOff = choice.fetches && !chosen.fetches
        choice = chosen
        keeping.keep(chosen)
        hear()
        if switchedOff || (!updates.fetched.isNone && !updates.isReady) { clear() }
        pressed = nil
        fetchNext = nil
        log.note("updates: chosen: \(chosen.check.rawValue), \(chosen.channel.rawValue); a newer version is \(chosen.fetches ? "fetched by itself" : "fetched on a press"), and \(chosen.installsAtQuit ? "installed at a quit" : "installed on a press")")
        if asks, !asked { wanted = now() }
        await tick()
    }

    // MARK: the install

    /// What the installer is handed of the version that is kept: the list
    /// that names it and its signature, as the feed gave them, and its
    /// image, open.
    private func handed() -> Install.Handed? {
        guard updates.isReady, let file = updates.file else { return nil }
        for kind in UpdateChannel.allCases where held[kind]?.version == updates.fetched {
            guard let answer = answers[kind], let (list, signature) = Release.split(answer), let image = images.open(file.name) else { continue }
            return Install.Handed(list: list, signature: signature, image: image)
        }
        return nil
    }

    /// The press to install: the newer version is handed to the installer,
    /// and where it now waits for this app to end, the app ends. What the
    /// installer finds wrong with the file has it fetched again.
    public func install() async {
        guard canInstall else { return }
        let version = updates.fetched
        guard let handed = handed() else {
            clear()
            notFetched = .notKept
            return
        }
        notInstalled = nil
        let answer = await installer.install(handed, opens: true)
        try? handed.image.close()
        switch answer {
        case .waits:
            isInstalling = true
            log.note("updates: version \(version) is handed to the installer; the app ends")
            quits()
        case .not(.notTheImage), .not(.noImage), .not(.notTheProjects):
            notInstalled = answer
            clear()
            log.note("updates: version \(version) was not installed: \(answer.word)")
        default:
            notInstalled = answer
            log.note("updates: version \(version) was not installed: \(answer.word)")
        }
    }

    /// What a quit hands the installer, and where the answer goes.
    public struct AtQuit: Sendable {
        public let handed: Install.Handed
        /// Keeps how the ask ended: said on any thread.
        public let said: @Sendable (InstallAnswer) -> Void
    }

    /// The app is quit: what the installer is to be handed now, where a
    /// quit installs. Nothing where that was not chosen, no version is
    /// ready, a press handed one over already, or the version was tried
    /// at a quit before.
    ///
    /// **The try is kept before anything is handed over**: the app ends,
    /// and the one that opens after must know of the try, or a version
    /// whose install leaves the old app standing would be copied and
    /// tried at every quit.
    public func atQuit() -> AtQuit? {
        guard here == .installs, !isInstalling,
              updates.installsAtQuit(chosen: choice.installsAtQuit, tried: quit?.version ?? .none),
              let handed = handed() else { return nil }
        let version = updates.fetched
        let keeping = keeping
        keeping.keep(QuitInstall(version: version))
        log.note("updates: version \(version) is handed to the installer as the app is quit")
        return AtQuit(handed: handed) { answer in
            keeping.keep(QuitInstall(version: version, answer: answer))
            try? handed.image.close()
        }
    }

    // MARK: what is said

    private var page: any UpdatePhrases { phrases().updates }

    /// "This is version 0.1.0, …", or why nothing is asked here.
    public var standing: String {
        // The version of no release is said of no build: such a build
        // says that it is none, whatever its installer finds, and before
        // the installer answered.
        guard !updates.own.isNone else { return page.noRelease }
        guard hasBegun else { return page.thisIs(updates.own) }
        switch here {
        case .installs, .tells: return page.thisIs(updates.own)
        case .nothing: return page.noRelease
        case nil: return page.installerDidNotAnswer
        }
    }

    /// Beside the part's name: that a version is out; nothing where none
    /// is told of.
    public var label: String? {
        guard asks, let told = updates.told else { return nil }
        return updates.isUnsafe ? page.isOutASecurityFix(told) : page.isOut(told)
    }

    /// The label is of a fault of security.
    public var isAFault: Bool { asks && updates.isUnsafe }

    /// What is out, or that nothing is; nothing before the feed answered.
    public var news: String? {
        guard asks else { return nil }
        if updates.isUnsafe { return page.hasAFault(updates.own, mends: updates.mends) }
        if updates.tells { return page.newerIsOut(updates.newest, of: day(updates.day)) }
        guard let asked, asked.heard else { return nil }
        return updates.check == .security ? page.noSecurityFix : page.noNewerVersion
    }

    /// The list's day, as the language writes one.
    private func day(_ written: String) -> String? {
        let parts = written.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])).map { phrases().longDay($0) }
    }

    /// Where a version is told of and cannot be installed here: why.
    public var byHand: String? {
        asks && updates.tells && here == .tells ? page.installedByHand : nil
    }

    /// Where the newer version's file stands: fetched, coming, not
    /// fetched and why, or not named by its list.
    public var file: String? {
        guard asks, here == .installs, let told = updates.told else { return nil }
        if updates.isReady { return page.isFetched(told) }
        if let fetching { return page.isFetching(fetching) }
        if updates.file == nil { return page.namesNoImage(told) }
        if let notFetched { return page.couldNotFetch(told, why: notFetched, triesAgain: choice.fetches) }
        return choice.fetches ? page.fetchesByItself(told) : nil
    }

    /// The button that fetches, where a press does.
    public var fetchButton: String? {
        guard asks, canFetch, let version = updates.toFetch, !choice.fetches || notFetched != nil else { return nil }
        return page.fetch(version)
    }

    /// The button that installs, where a version is ready; it is dimmed
    /// where `canInstall` is not so.
    public var installButton: String? {
        asks && here == .installs && updates.isReady ? page.installAndRestart(updates.fetched) : nil
    }

    /// Under that button: why it waits, that the app ends, or that a quit
    /// installs.
    public var installNote: String? {
        guard installButton != nil else { return nil }
        if isInstalling { return page.closesToInstall }
        if plays() { return page.installWaitsForThePlay }
        return updates.installsAtQuit(chosen: choice.installsAtQuit, tried: quit?.version ?? .none) ? page.installedWhenQuit : nil
    }

    /// What went wrong with an install: a press's, or a quit's.
    public var problem: String? {
        if let notInstalled, let told = updates.told { return page.wasNotInstalled(told, why: notInstalled) }
        if let quit { return page.wasNotInstalledAtQuit(quit.version, still: updates.own, why: quit.answer) }
        return nil
    }

    /// How the asking stands.
    public var asking: String? {
        guard here == .installs || here == .tells, updates.couldAsk else { return nil }
        guard asks else { return page.asksNobody }
        if isAsking { return page.isAsking }
        guard let asked else { return page.hasNotAsked }
        let when = when(asked.at)
        return notHeard.map { page.learntNothing(when, why: $0) } ?? page.asked(when)
    }

    /// "at 21:40" of today, "on 1 January, at 21:40" of another day.
    private func when(_ moment: Date) -> String {
        let book = phrases()
        return Calendar.current.isDate(moment, inSameDayAs: now()) ? book.updates.at(hour: book.hour(moment))
            : book.updates.on(day: book.dayAndMonth(moment), hour: book.hour(moment))
    }

    /// The one line outside the settings: that a version is ready, or that
    /// the one that runs has a fault of security. Nothing else.
    public var foot: String? {
        guard asks else { return nil }
        if updates.isUnsafe { return page.isOutASecurityFix(updates.mends) }
        return here == .installs && updates.isReady ? page.isReady(updates.fetched) : nil
    }

    /// Whether the choices can be made at all: not where nothing is asked
    /// whatever is chosen.
    public var hasChoices: Bool {
        (here == .installs || here == .tells) && updates.couldAsk
    }

    /// Whether the two boxes are shown: only where something installs.
    public var installsHere: Bool { here == .installs }
}
