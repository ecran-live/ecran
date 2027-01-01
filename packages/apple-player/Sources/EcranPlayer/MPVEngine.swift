import Domain
import Foundation
import Libmpv
import Networking
// Swift 5 mode, state on its own queues and locks (see `packages/apple-kit/Package.swift`).
@preconcurrency import Playback

/// The playback port over libmpv and the package's
/// downloader.
///
/// **The local path:** the downloader fetches the file into a `ByteStore`
/// in `Caches`, and mpv reads it through the bridge, loaded paused. mpv is
/// given the file once its size is known, so no read ever waits on the
/// network without a cookie to cancel it through.
/// **A file over the storage budget** comes the same way, a part of it here
/// at a time: mpv itself is never on the network.
/// **A file kept ready** (the next episode): once its own file is whole
/// the engine has the shelf fetch the file it was asked to keep, and
/// leaves it there when it stops. An engine whose file is on the shelf
/// takes it, download and all, instead of starting one.
/// **Its own file, kept** (a play left in the middle): told so when it
/// stops, the engine puts its file on the shelf instead of removing it,
/// and the play that takes this up again finds it there.
///
/// It reports facts and decides nothing: the gate and the stall count are
/// the screen model's. Every piece of state lives on `queue`; the public
/// methods only hand work to it.
public final class MPVEngine: PlaybackEngine, @unchecked Sendable {
    /// What mpv draws into, for the player's screen to show.
    @MainActor public let surface: MPVSurface

    private let userAgent: String
    /// How its downloads are run: the downloader's numbers, and what the
    /// server sends in place of a file.
    private let tuning: Downloader.Tuning
    private let shelf: FileShelf
    /// What a file may take of the storage; nil when it cannot be read.
    private let budget: @Sendable () -> DiskBudget?
    /// Where the files were read when they last played; nil: nothing is remembered.
    private let places: (any PlaceMemory)?
    private let layer: UnsafeMutableRawPointer
    private let queue = DispatchQueue(label: "mpv-engine", qos: .userInitiated)
    private let events: AsyncStream<TimedEngineEvent>
    private let continuation: AsyncStream<TimedEngineEvent>.Continuation

    private var url: URL?
    private var startAt: Double?
    private var core: MPVCore?
    private var store: ByteStore?
    private var downloader: Downloader?
    /// The pictures over the bar's knob, from the file in `store`.
    private var scenes: FileScenes?
    private var sampler: DispatchSourceTimer?
    private var glancer: DispatchSourceTimer?
    private var pulse: DispatchSourceTimer?
    private var started = false
    private var stopped = false
    private var firstFrameShown = false
    /// The file is not to be opened yet (`holdPicture`), and what was
    /// to be opened meanwhile: the bridge's address.
    private var pictureHeld = false
    private var heldTarget: String?
    /// What decodes the picture, as the log last said it.
    private var decoderSaid: String?
    /// The file is loaded: its tracks are whole, and mpv has turned the
    /// file's own defaults on.
    private var fileLoaded = false
    private var reportedTracks: [MediaTrack]?
    private var reportedVideo: VideoFormat?
    /// How the subtitles are drawn, kept for a core made later (the
    /// order may come before `start`).
    private var look = SubtitleLook.standard
    /// How loud, where the app has a say in it; nil: as loud as the device plays.
    private var sound: Sound?
    private var subtitlesLifted = false
    /// To keep ready, once this play's own file is whole.
    private var wanted: PlaybackRequest?
    /// What this play had the shelf fetch.
    private var keptKey: FileKey?
    /// Which file this play's own is, for the shelf to know it by.
    private var ownKey: FileKey?
    /// Where this file was read when it last played, as it was
    /// remembered at this play's start, and as this play finds it:
    /// its index, and where the player is reading.
    private var remembered: FilePlaces?
    private var noted: FilePlaces?
    /// Where the player has been reading in the last minute of film.
    private var trail = ReadingTrail()
    /// What was last written of this file's places, and when: a play
    /// is not always left through `stop` (the app left by the TV
    /// button and closed, or ended by tvOS overnight; a play left so
    /// was once seen to have remembered nothing).
    private var keptPlaces: FilePlaces?
    private var keptPlacesAt = DispatchTime.now()
    /// This play's opening has waited for the file's index: where it
    /// waits after that is not the index.
    private var indexNoted = false

    @MainActor
    public init(userAgent: String, shelf: FileShelf, places: (any PlaceMemory)? = nil, tuning: Downloader.Tuning = .init(),
         budget: @escaping @Sendable () -> DiskBudget? = { DiskBudget.read() }) {
        self.userAgent = userAgent
        self.tuning = tuning
        self.shelf = shelf
        self.places = places
        self.budget = budget
        let surface = MPVSurface()
        self.surface = surface
        // The surface keeps the layer alive for as long as the engine is.
        layer = Unmanaged.passUnretained(surface.metalLayer).toOpaque()
        (events, continuation) = AsyncStream<TimedEngineEvent>.makeStream()
    }

    // MARK: the port

    public func start(_ request: PlaybackRequest, at position: Double?) -> AsyncStream<TimedEngineEvent> {
        queue.async { [self] in
            guard !started, !stopped else { return }
            started = true
            guard let url = request.row.url else {
                emit(.failed("This row has no address to play from."))
                return
            }
            self.url = url
            startAt = position
            open(url, request.row, key: request.fileKey)
        }
        return events
    }

    public func holdPicture() {
        queue.async { [self] in pictureHeld = true }
    }

    public func openPicture() {
        queue.async { [self] in
            guard pictureHeld else { return }
            pictureHeld = false
            guard !stopped, let target = heldTarget, let core else { return }
            heldTarget = nil
            emit(.note("the TV has answered: mpv opens the file"))
            load(target, on: core)
        }
    }

    public func setPaused(_ paused: Bool) {
        queue.async { [self] in
            core?.set("pause", to: paused)
            // Let go: the start gate is behind it.
            if !paused { stopGlances() }
            // A pause may be the last this play is heard of (the app
            // left with the play paused, and closed).
            if paused { keepPlaces() }
        }
    }

    public func seek(by seconds: Double) {
        seek([String(format: "%g", seconds), "relative"])
    }

    public func seek(to seconds: Double) {
        seek([String(format: "%.3f", seconds), "absolute"])
    }

    /// mpv's `seek`, with where to and how it is meant.
    private func seek(_ target: [String]) {
        queue.async { [self] in
            guard let core else { return }
            core.command(["seek"] + target)
            guard let store, let downloader else { return }
            // mpv acts on the seek only once its demuxer is out of the
            // read it sits in. If that read is waiting on the download,
            // fail it: the seek is queued by now, so the demuxer goes
            // straight to it. That read and no other: one that began
            // since is the seek's own, at the new place, and failing it
            // breaks the file for mpv (`ByteStore.interruptBlocked`).
            if let stuck = store.blockedRead {
                queue.asyncAfter(deadline: .now() + 0.1) { [self] in
                    guard self.core != nil else { return }
                    if store.interruptBlocked(ifStill: stuck) {
                        emit(.note("seek while a read was blocked: read interrupted"))
                    }
                }
            }
            // Once mpv reads at the new place, the download follows it.
            queue.asyncAfter(deadline: .now() + 0.5) { downloader.readerMoved() }
        }
    }

    /// tvOS ends the hardware decoder's session of an app it sends to
    /// the background (seen on an Apple TV: `Failed to decode
    /// frame (invalid session, -12903)` at the first frame after, six
    /// more failures, and mpv decoding the rest of the file by
    /// software). A change of `hwdec` has mpv make its decoder anew and
    /// seek, exactly, to the frame it shows: off and on again, so that
    /// the first frame asked for meets a session that is there.
    public func renewPicture() {
        queue.async { [self] in
            guard let core else { return }
            core.set("hwdec", to: "no")
            core.set("hwdec", to: MPVPreset.hardwareDecoder)
            emit(.note("the picture's decoder was made anew: the app had been in the background"))
        }
    }

    public func goOn(as request: PlaybackRequest) {
        queue.async { [self] in
            guard !stopped, let downloader, let url = request.row.url, request.fileKey == ownKey else { return }
            self.url = url
            downloader.goOn(from: url, trust: Self.trust(request.row))
        }
    }

    public func select(_ kind: MediaTrack.Kind, track id: Int?) {
        queue.async { [self] in core?.select(kind, track: id) }
    }

    public func draw(subtitles look: SubtitleLook) {
        queue.async { [self] in
            self.look = look
            core?.draw(subtitles: look)
        }
    }

    public func play(at sound: Sound) {
        queue.async { [self] in
            self.sound = sound
            core?.play(at: sound)
        }
    }

    public func liftSubtitles(_ lifted: Bool) {
        queue.async { [self] in
            subtitlesLifted = lifted
            core?.liftSubtitles(lifted)
        }
    }

    public func keepReady(_ request: PlaybackRequest?) {
        queue.async { [self] in
            guard !stopped else { return }
            guard let request else {
                wanted = nil
                if let key = keptKey, shelf.drop(AnyHashable(key)) { emit(.note("next file: removed")) }
                keptKey = nil
                return
            }
            wanted = request
            keepIfWhole()
        }
    }

    /// The file's picture at a place, from what of it is on this Apple
    /// TV; none before the file is loaded.
    public func picture(near seconds: Double) async -> ScenePicture? {
        let scenes = await withCheckedContinuation { (continuation: CheckedContinuation<FileScenes?, Never>) in
            // The engine's own, said in full: the bare word is also the
            // value this line makes, and an older compiler reads it so.
            queue.async { [self] in continuation.resume(returning: fileLoaded && !stopped ? self.scenes : nil) }
        }
        return await scenes?.picture(near: seconds)
    }

    public func stop(keepingFile: Bool) {
        queue.async { [self] in
            guard !stopped else { return }
            stopped = true
            // Before the file is handed on or removed: its second reader lets go.
            closeScenes()
            // A file on the shelf stays there, for the play that takes it.
            wanted = nil
            sampler?.cancel()
            sampler = nil
            stopGlances()
            pulse?.cancel()
            pulse = nil
            if keepingFile, let ownKey, let store, let downloader {
                // Cancels any blocked read, then closes the stream: no
                // callback runs after this returns, so the store is
                // nobody's until the shelf has it. The download is not
                // stopped: it goes on there. The shelf takes nothing
                // that has no byte, or whose download failed.
                core?.destroy()
                core = nil
                shelf.keep(key: AnyHashable(ownKey), store: store, downloader: downloader)
            } else {
                downloader?.stop()
                core?.destroy()
                core = nil
                store?.close(delete: true)
            }
            // Where this play read the file, for the next play of it.
            keepPlaces()
            downloader = nil
            store = nil
            continuation.finish()
        }
    }

    /// Who may answer for a version: whoever shows the key it came with. A
    /// key that cannot be read is shown by nobody.
    private static func trust(_ row: StreamRow) -> Downloader.Trust? {
        guard let key = row.heldTo else { return nil }
        let held = HeldKey(key)
        return { held?.isShown(by: $0) ?? false }
    }

    // MARK: opening (on `queue`)

    private func open(_ url: URL, _ row: StreamRow, key: FileKey) {
        ownKey = key
        // The shelf gives this file if it holds it, and drops any other.
        if let kept = shelf.take(AnyHashable(key)) {
            adopt(kept)
            return
        }
        let store: ByteStore
        do {
            store = try ByteStore(directory: ByteStore.directory, name: "\(UUID().uuidString).part")
        } catch {
            emit(.failed("The file cannot be kept on this device: \(error.localizedDescription)."))
            return
        }
        let downloader = Downloader(url: url, trust: Self.trust(row), store: store, userAgent: userAgent, tuning: tuning)
        downloader.onNote = { [weak self] text in self?.emit(.note(text)) }
        downloader.onSize = { [weak self] size in self?.downloadSized(size) }
        downloader.onFailure = { [weak self] message in self?.downloadFailed(message) }
        downloader.onComplete = { [weak self] in self?.downloadWhole() }
        downloader.onWord = { [weak self] word, nothingHere in self?.downloadSaid(word, nothingHere) }
        downloader.onWanted = { [weak self] byte in self?.queue.async { self?.openingWanted(byte) } }
        // What the file's last play read first is fetched right after
        // its head, before anybody reads: while the TV set switches the
        // file is not open, and those seconds would otherwise go to its
        // first megabytes, which a play taken up in the middle does
        // not read.
        remembered = places?.places(of: key.name)
        if let remembered {
            let first = remembered.first(startingAt: startAt)
            if !first.isEmpty {
                emit(.note("places: this file was read here before"
                    + (remembered.index.map { ": its index is at byte \($0)" } ?? "")
                    + (first.count > 1 ? ", and it is taken up near where it was left" : "")
                    + "; fetched ahead of its opening"))
                downloader.fetchFirst(first, ifSizeIs: remembered.size)
            }
        }
        self.store = store
        self.downloader = downloader
        scenes = FileScenes(store: store) { [weak self] text in self?.emit(.note(text)) }
        // The core is made beside the first request, not after it.
        guard let core = makeCore() else { return }
        let registered = Bridge.register(on: core.raw!, store: store)
        if registered < 0 { emit(.note("mpv error stream_cb_add_ro: \(String(cString: mpv_error_string(registered)))")) }
        startClocks()
        downloader.start()
    }

    /// The file was kept ready while the one before it played, or left
    /// on the shelf by a play of it that was left: its store and its
    /// downloader are this play's from here, and the download, if it
    /// is not over, simply goes on.
    private func adopt(_ kept: KeptFile) {
        store = kept.store
        downloader = kept.downloader
        remembered = ownKey.flatMap { places?.places(of: $0.name) }
        scenes = FileScenes(store: kept.store) { [weak self] text in self?.emit(.note(text)) }
        let state = kept.downloader.handOver(onNote: { [weak self] text in self?.emit(.note(text)) },
                                             onSize: { [weak self] size in self?.downloadSized(size) },
                                             onFailure: { [weak self] message in self?.downloadFailed(message) },
                                             onComplete: { [weak self] in self?.downloadWhole() },
                                             onWord: { [weak self] word, nothingHere in self?.downloadSaid(word, nothingHere) })
        emit(.note(String(format: "kept ready on this Apple TV: %.0f of %.0f MiB local%@", Double(state.local) / 1_048_576,
                          Double(state.size ?? 0) / 1_048_576, state.complete ? " (whole file)" : "")))
        guard let core = makeCore() else { return }
        let registered = Bridge.register(on: core.raw!, store: kept.store)
        if registered < 0 { emit(.note("mpv error stream_cb_add_ro: \(String(cString: mpv_error_string(registered)))")) }
        startClocks()
        if let failure = state.failure {
            downloadFailed(failure)
        } else if let size = state.size {
            sized(size)
        }
    }

    // The downloader's four reports, from its queue.

    private func downloadSized(_ size: Int64) {
        queue.async { [self] in sized(size) }
    }

    private func downloadFailed(_ message: String) {
        emit(.failed("The download failed: \(message)."))
    }

    private func downloadSaid(_ word: Downloader.Word, _ nothingHere: Bool) {
        guard let word = PlayWord(rawValue: word.rawValue) else { return }
        emit(.said(word, nothingHere: nothingHere))
    }

    private func downloadWhole() {
        queue.async { [self] in keepIfWhole() }
    }

    /// Has the shelf fetch the file this play was asked to keep ready,
    /// once its own file is whole: one connection at a time.
    private func keepIfWhole() {
        guard !stopped, let request = wanted, let downloader, downloader.snapshot().complete else { return }
        wanted = nil
        guard let url = request.row.url else { return }
        let key = request.fileKey
        keptKey = key
        emit(.note("next file: \(request.heading) is fetched onto this Apple TV"))
        shelf.fetch(key: AnyHashable(key), url: url, trust: Self.trust(request.row), userAgent: userAgent, tuning: tuning, budget: budget) { [weak self] text in
            self?.emit(.note("next file: \(text)"))
        }
    }

    /// The first answer has given the file's size: the file alone decides
    /// its path.
    /// Writes where this play has read the file, for the next play of
    /// it, where that has changed since it was last written.
    private func keepPlaces() {
        keptPlacesAt = .now()
        guard let noted, let ownKey, noted != (keptPlaces ?? remembered) else { return }
        places?.remember(noted, of: ownKey.name)
        keptPlaces = noted
    }

    /// The opening waited for a byte that was not here, before its
    /// first picture: where the file's index is, if it is at its end.
    private func openingWanted(_ byte: Int64) {
        guard !stopped, !firstFrameShown, !indexNoted else { return }
        if noted?.openingWanted(byte) == true { indexNoted = true }
    }

    private func sized(_ size: Int64) {
        guard !stopped, let core else { return }
        // What was remembered of this very file is this play's to add to.
        noted = remembered?.size == size ? remembered : FilePlaces(size: size)
        // What is already here (a file kept ready) has been paid for:
        // the budget is held against the bytes still to come.
        let toCome = size - (store?.reading().local ?? 0)
        if let budget = budget(), !budget.holds(toCome) {
            emit(.note(String(format: "too large to keep: %.2f GB still to come against a budget of %.2f GB",
                              Double(toCome) / 1e9, Double(budget.budget) / 1e9)))
            guard let window = budget.window, let downloader else {
                emit(.failed("The file cannot be kept on this device: too little of its storage is free."))
                return
            }
            downloader.keep(within: window)
            emit(.note(String(format: "kept a part at a time: %.2f GB of it", Double(window) / 1e9)))
        }
        emit(.note("bridge: \(size) bytes; mpv opens the local file, held paused for the start gate"))
        load(Bridge.uri, on: core)
    }

    /// The second reader of the file lets go of it.
    private func closeScenes() {
        scenes?.close()
        scenes = nil
    }

    private func makeCore() -> MPVCore? {
        let core = MPVCore(layer: layer, options: MPVPreset.options,
                           observing: [("paused-for-cache", MPV_FORMAT_FLAG), ("pause", MPV_FORMAT_FLAG),
                                       ("eof-reached", MPV_FORMAT_FLAG), ("time-pos", MPV_FORMAT_DOUBLE),
                                       ("duration", MPV_FORMAT_DOUBLE),
                                       // Read when they change: which tracks there are, which are on.
                                       ("track-list", MPV_FORMAT_NONE), ("aid", MPV_FORMAT_NONE),
                                       ("sid", MPV_FORMAT_NONE),
                                       // And what the picture is, once one was decoded.
                                       ("video-params", MPV_FORMAT_NONE)],
                           onProblem: { [weak self] in self?.emit(.note($0)) },
                           onWake: { [weak self] in
                               guard let self else { return }
                               queue.async { self.drain() }
                           })
        guard let core else {
            emit(.failed("The player could not be started."))
            return nil
        }
        self.core = core
        core.draw(subtitles: look)
        if let sound { core.play(at: sound) }
        core.liftSubtitles(subtitlesLifted)
        fileLoaded = false
        reportedTracks = nil
        reportedVideo = nil
        return core
    }

    private func load(_ target: String, on core: MPVCore) {
        // The TV set is switching: the file is opened when it has
        // answered (`openPicture`), so that nothing is drawn meanwhile.
        // The download goes on.
        if pictureHeld {
            heldTarget = target
            emit(.note("the file is not opened while the TV switches"))
            return
        }
        if let startAt { core.set("start", to: String(format: "%.3f", startAt)) }
        core.command(["loadfile", target, "replace"])
    }

    // MARK: mpv's events (on `queue`)

    private func drain() {
        core?.drain { event in
            switch event {
            case .flag("paused-for-cache", let value): emit(.starved(value))
            case .flag("pause", let value): emit(.paused(value))
            case .flag("eof-reached", let value):
                // Said as the player says it: an end that never comes
                // (a jump into a file's last second) is told by its absence.
                emit(.note("mpv: eof-reached=\(value ? "yes" : "no")"))
                emit(.endOfFile(value))
            case .number("time-pos", let value): emit(.position(value))
            case .number("duration", let value): emit(.duration(value))
            case .changed("track-list"), .changed("aid"), .changed("sid"): reportTracks()
            case .changed("video-params"): reportVideo()
            case .flag, .number, .changed: break
            case .fileLoaded:
                emit(.note("file loaded"))
                fileLoaded = true
                reportTracks()
                // The file's chapters are read with its header: once.
                emit(.chapters(self.core?.chapters() ?? []))
            case .playbackRestart:
                emit(firstFrameShown ? .seekLanded : .firstFrame)
                // The player has settled where it plays: the download
                // follows its reads from here, whatever was fetched
                // ahead of them (a no-op where it is there already).
                if !firstFrameShown { downloader?.readerMoved() }
                let isTheFirst = !firstFrameShown
                firstFrameShown = true
                if isTheFirst { startGlances() }
            case .endFile(let error):
                if let error { emit(.failed("The player could not go on: \(error).")) }
            case .log(let text): emit(.note(redacted(text)))
            }
        }
    }

    /// The file's tracks and which are on, when that is news. Not before
    /// the file is loaded: until then the list is still being made, and
    /// mpv has not yet turned the file's own defaults on.
    private func reportTracks() {
        guard fileLoaded, let core else { return }
        let tracks = core.tracks()
        guard tracks != reportedTracks else { return }
        reportedTracks = tracks
        emit(.tracks(tracks))
    }

    /// What the file's picture is, when that is news: mpv says it with
    /// the first picture it decodes, and again after every seek.
    private func reportVideo() {
        guard let video = core?.videoFormat(), video != reportedVideo else { return }
        reportedVideo = video
        emit(.video(video))
        #if !os(tvOS)
        // Where a view changes its size (a Mac's window, an iPhone that
        // is turned, an iPad's window) the surface places what mpv drew
        // by the film's shape, as it is shown.
        if let shape = video.shownShape {
            Task { @MainActor [surface] in surface.film = shape }
        }
        #endif
    }

    // MARK: the clocks (on `queue`)

    private func startClocks() {
        let sampler = DispatchSource.makeTimerSource(queue: queue)
        sampler.schedule(deadline: .now() + 1, repeating: 1.0, leeway: .milliseconds(20))
        sampler.setEventHandler { [weak self] in self?.sample() }
        sampler.resume()
        self.sampler = sampler
        let pulse = DispatchSource.makeTimerSource(queue: queue)
        pulse.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
        pulse.setEventHandler { [weak self] in
            guard let self else { return }
            emit(.pulse(readBlocked: store?.readBlocked ?? false, waitingOn: Self.words(downloader?.waitingOn)))
        }
        pulse.resume()
        self.pulse = pulse
    }

    /// Which decoder the picture comes from, when that is news: the
    /// Apple TV's own, or mpv's by software (what it falls back to when
    /// the hardware one fails, for the rest of the file).
    private func reportDecoder() {
        guard firstFrameShown, let now = core?.text("hwdec-current"), now != decoderSaid else { return }
        emit(.note(now == "no" ? "picture: decoded by software" + (decoderSaid == nil ? "" : " from here on (it was \(decoderSaid ?? ""))")
                : "picture: decoded by the Apple TV's hardware (\(now))" + (decoderSaid == nil ? "" : " again")))
        decoderSaid = now
    }

    /// The first picture is on the screen and held for the app's start
    /// gate: what is local is said now and four times a second, until
    /// the play is let go (a file that was here already once waited
    /// most of a second for nothing but the seconds' clock). Not for
    /// longer than a minute: a start that slow has the seconds.
    private func startGlances() {
        var left = 240
        let glancer = DispatchSource.makeTimerSource(queue: queue)
        glancer.schedule(deadline: .now(), repeating: 0.25, leeway: .milliseconds(10))
        glancer.setEventHandler { [weak self] in
            guard let self else { return }
            left -= 1
            if left <= 0 { stopGlances() } else { takeSample(asAGlance: true) }
        }
        glancer.resume()
        self.glancer = glancer
    }

    private func stopGlances() {
        glancer?.cancel()
        glancer = nil
    }

    /// Once a second: what is local, how far ahead of the playback
    /// position that reaches, and what the download waits on.
    private func sample() {
        reportDecoder()
        takeSample()
    }

    private func takeSample(asAGlance: Bool = false) {
        guard let core else { return }
        let cache = core.cacheState()
        let duration = core.number("duration") ?? 0
        guard let downloader, let store else { return }
        let position = core.number("time-pos") ?? startAt ?? 0
        let d = downloader.snapshot()
        let r = store.reading()
        let ahead = d.size.flatMap { size in
            Ahead.seconds(position: position, duration: duration, demuxEnd: cache?.cacheEnd, size: size,
                          readerPos: r.readerPos, complete: d.complete) { store.localEnd(from: $0) }
        }
        // Where the player reads, for the next play of this file.
        if firstFrameShown, !asAGlance, let end = cache?.cacheEnd {
            trail.reading(seconds: end, byte: r.readerPos)
            noted?.playing(at: position, trail: trail, duration: duration)
            // Written every ten seconds of a play, not only at its end.
            if DispatchTime.now().uptimeNanoseconds - keptPlacesAt.uptimeNanoseconds >= 10_000_000_000 { keepPlaces() }
        }
        let kept = keptKey.flatMap { shelf.progress(of: AnyHashable($0)) }
            .map { EngineSample.Kept(localBytes: $0.local, sizeBytes: $0.size, complete: $0.complete) }
        let sample = EngineSample(ahead: ahead, localBytes: d.local, sizeBytes: d.size, bytesPerSecond: d.bytesPerSec,
                                  arriving: Ahead.arriving(bytesPerSecond: d.bytesPerSec, size: d.size, duration: duration),
                                  waitingOn: Self.words(d.waitingOn), complete: d.complete,
                                  inParts: store.keptWithin != nil, resting: d.resting,
                                  readBlocked: r.blockedReads > 0, blockedFor: r.blockedFor,
                                  durationKnown: duration > 0, connections: d.connections, hangs: d.hangs,
                                  answeredInMs: d.answeredInMs, kept: kept)
        emit(asAGlance ? .glance(sample) : .sample(sample))
    }

    // MARK: small things

    /// Thread-safe: the downloader's notes come from its own queue.
    private func emit(_ event: EngineEvent) {
        continuation.yield(TimedEngineEvent(at: Date(), event))
    }

    /// The downloader says "nothing" when it waits on nothing.
    private static func words(_ waitingOn: String?) -> String? {
        guard let waitingOn, !waitingOn.hasPrefix("nothing") else { return nil }
        return waitingOn
    }

    /// mpv knows no address but the bridge's. Were one ever in a line of
    /// its log, a server's may open something: no line leaves the engine
    /// with one in it.
    private func redacted(_ text: String) -> String {
        guard text.contains("://") else { return text }
        return text.replacingOccurrences(of: #"[A-Za-z][A-Za-z0-9+.-]*://\S+"#, with: "<address>", options: .regularExpression)
    }
}
