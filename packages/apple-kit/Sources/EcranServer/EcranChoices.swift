import Domain
import Foundation

// What a profile chose, as the contract writes it: its `choices` and
// `choices-told`.

/// What is in both: each choice where there is something to say, with how
/// long ago it was made. No moment of a clock is on the wire.
struct ChoicesWire: Codable, Equatable {
    struct Subtitles: Codable, Equatable {
        let language: String?
        /// Said where there are none, and not at all otherwise.
        let off: Bool?
        let ago: Int
    }

    struct Look: Codable, Equatable {
        let size: String
        let background: Bool
        let ago: Int
    }

    struct Intros: Codable, Equatable {
        let skip: Bool
        let ago: Int
    }

    struct Cleared: Codable, Equatable {
        let ago: Int
    }

    /// A track in words that find its like in another file. Each member
    /// is said where there is something to say; the three that are so or
    /// not are said where they are so, and not at all otherwise.
    struct Wish: Codable, Equatable {
        var language: String?
        /// The track's own name, as a file says it: somebody else's text.
        var name: String?
        var channels: Int?
        var forced: Bool?
        var sounds: Bool?
        var off: Bool?

        /// The longest a track's own name is, in characters, and the most
        /// channels a track is said to have.
        static let longestName = 64
        static let mostChannels = 64

        /// A wish for the sound; nil where its language is none the
        /// contract writes. A name the contract does not take is left
        /// out: the track is then said by its other words.
        init?(sound wish: TrackWish) {
            guard wish.language.map(Self.isALanguage) ?? true else { return nil }
            language = wish.language
            name = wish.name.flatMap { Self.isAName($0) ? $0 : nil }
            channels = wish.channels.flatMap { (1...Self.mostChannels).contains($0) ? $0 : nil }
        }

        /// A wish for the subtitles, or that they were chosen away.
        init?(subtitles wish: SubtitleWish) {
            switch wish {
            case .off:
                off = true
            case .track(let wish):
                guard wish.language.map(Self.isALanguage) ?? true else { return nil }
                language = wish.language
                name = wish.name.flatMap { Self.isAName($0) ? $0 : nil }
                forced = wish.isForced ? true : nil
                sounds = wish.isForHardOfHearing ? true : nil
            }
        }

        private var saidWell: Bool {
            (language.map(Self.isALanguage) ?? true) && (name.map(Self.isAName) ?? true) && forced != false && sounds != false && off != false
        }

        /// Nil for a sound that is not as the contract says.
        var sound: TrackWish? {
            guard saidWell, forced == nil, sounds == nil, off == nil, channels.map({ (1...Self.mostChannels).contains($0) }) ?? true else { return nil }
            return TrackWish(language: language, name: name, channels: channels)
        }

        /// Nil for subtitles that are not as the contract says.
        var subtitles: SubtitleWish? {
            guard saidWell, channels == nil else { return nil }
            if off == true { return language == nil && name == nil && forced == nil && sounds == nil ? .off : nil }
            return .track(TrackWish(language: language, name: name, isForced: forced == true, isForHardOfHearing: sounds == true))
        }

        /// Two or three small letters, and at most three parts more of
        /// one to eight small letters and digits: "en", "pt-br".
        static func isALanguage(_ language: String) -> Bool {
            let parts = language.split(separator: "-", omittingEmptySubsequences: false).map { Array($0.utf8) }
            let small = { (c: UInt8) in (0x61...0x7a).contains(c) }, digit = { (c: UInt8) in (0x30...0x39).contains(c) }
            guard let first = parts.first, (2...3).contains(first.count), first.allSatisfy(small), parts.count <= 4 else { return false }
            return parts.dropFirst().allSatisfy { (1...8).contains($0.count) && $0.allSatisfy { small($0) || digit($0) } }
        }

        /// Text of one to 64 characters, none of them a control character.
        static func isAName(_ name: String) -> Bool {
            !name.isEmpty && name.unicodeScalars.count <= longestName && !name.unicodeScalars.contains { $0.value < 0x20 || (0x7f...0x9f).contains($0.value) }
        }
    }

    struct Tracks: Codable, Equatable {
        struct IDs: Codable, Equatable { let imdb: String }
        let ids: IDs
        var audio: Wish?
        var subtitles: Wish?
        let ago: Int

        /// Nil for what the contract has no tracks for: another id than
        /// IMDb's, nothing chosen, or a language it does not write.
        init?(_ kept: KeptTrackChoice, now: Date) {
            guard kept.titleID.isAnIMDbID, !kept.choice.isEmpty else { return nil }
            ids = IDs(imdb: kept.titleID)
            if let wish = kept.choice.audio {
                guard let said = Wish(sound: wish) else { return nil }
                audio = said
            }
            if let wish = kept.choice.subtitles {
                guard let said = Wish(subtitles: wish) else { return nil }
                subtitles = said
            }
            ago = ChoicesWire.ago(of: kept.at, now: now)
        }

        /// Nil for tracks that are not as the contract says.
        func kept(now: Date) -> KeptTrackChoice? {
            guard ids.imdb.isAnIMDbID, let at = ChoicesWire.moment(ago, now: now), audio != nil || subtitles != nil else { return nil }
            var choice = TrackChoice()
            if let audio {
                guard let wish = audio.sound else { return nil }
                choice.audio = wish
            }
            if let subtitles {
                guard let wish = subtitles.subtitles else { return nil }
                choice.subtitles = wish
            }
            return KeptTrackChoice(titleID: ids.imdb, choice: choice, at: at)
        }
    }

    var subtitles: Subtitles?
    var look: Look?
    var intros: Intros?
    var cleared: Cleared?
    var tracks: [Tracks]?

    /// Whole seconds, and never of the future.
    static func ago(of moment: Date, now: Date) -> Int {
        min(PlaceWire.longestAgo, max(0, Int(now.timeIntervalSince(moment).rounded())))
    }

    static func moment(_ ago: Int, now: Date) -> Date? {
        (0...PlaceWire.longestAgo).contains(ago) ? now.addingTimeInterval(-Double(ago)) : nil
    }

    /// Two or three small letters: the subtitles that are on by
    /// themselves are of a language without its region.
    static func isALanguageByItself(_ language: String) -> Bool {
        (2...3).contains(language.utf8.count) && language.utf8.allSatisfy { (0x61...0x7a).contains($0) }
    }

    /// What a device says. What the contract has no words for is left
    /// out, and told to nobody.
    init(_ choices: Choices, now: Date) {
        if let chosen = choices.subtitles {
            switch chosen.value {
            case .off:
                subtitles = Subtitles(language: nil, off: true, ago: Self.ago(of: chosen.at, now: now))
            case .language(let code) where Self.isALanguageByItself(code):
                subtitles = Subtitles(language: code, off: nil, ago: Self.ago(of: chosen.at, now: now))
            case .language:
                break
            }
        }
        if let chosen = choices.look {
            look = Look(size: chosen.value.size.rawValue, background: chosen.value.hasBackground, ago: Self.ago(of: chosen.at, now: now))
        }
        if let chosen = choices.skipsIntros {
            intros = Intros(skip: chosen.value, ago: Self.ago(of: chosen.at, now: now))
        }
        if let moment = choices.cleared {
            cleared = Cleared(ago: Self.ago(of: moment, now: now))
        }
        let said = choices.tracks.compactMap { Tracks($0, now: now) }
        tracks = said.isEmpty ? nil : said
    }

    var saysNothing: Bool {
        subtitles == nil && look == nil && intros == nil && cleared == nil && tracks == nil
    }

    /// Nil for choices that are not as the contract says.
    func choices(now: Date) -> Choices? {
        var read = Choices()
        if let subtitles {
            guard let at = Self.moment(subtitles.ago, now: now), subtitles.off != false else { return nil }
            switch (subtitles.language, subtitles.off) {
            case (let code?, nil) where Self.isALanguageByItself(code): read.subtitles = .init(.language(code), at: at)
            case (nil, true): read.subtitles = .init(.off, at: at)
            default: return nil
            }
        }
        if let look {
            guard let at = Self.moment(look.ago, now: now), let size = SubtitleLook.Size(rawValue: look.size) else { return nil }
            read.look = .init(SubtitleLook(size: size, hasBackground: look.background), at: at)
        }
        if let intros {
            guard let at = Self.moment(intros.ago, now: now) else { return nil }
            read.skipsIntros = .init(intros.skip, at: at)
        }
        if let cleared {
            guard let at = Self.moment(cleared.ago, now: now) else { return nil }
            read.cleared = at
        }
        for tracks in tracks ?? [] {
            guard let kept = tracks.kept(now: now) else { return nil }
            read.tracks.append(kept)
        }
        return read
    }
}

/// `choices`: what changed, the mark, and whether it is everything.
struct ChoicesAnswer: Decodable {
    static let most = 300

    let said: ChoicesWire
    let mark: String
    let whole: Bool

    enum CodingKeys: CodingKey { case tracks, mark, whole }

    init(from decoder: any Decoder) throws {
        said = try ChoicesWire(from: decoder)
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mark = try container.decode(String.self, forKey: .mark)
        // Said only where it is so.
        let wholeSaid = try container.decodeIfPresent(Bool.self, forKey: .whole)
        whole = wholeSaid ?? false
        // The tracks are always said, and none where none changed.
        guard let tracks = said.tracks, tracks.count <= Self.most, EcranStandings.isAMark(mark), wholeSaid != false else {
            throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "choices that are not as the contract says"))
        }
    }
}

/// What a profile chose on an Ecran server: `POST` and
/// `GET /v1/profiles/{profile}/choices`.
struct EcranChoices: ChoiceKeeping {
    /// The tracks of how many titles the contract takes at once.
    static let tracksAtOnce = 4

    let ask: ServerAsk
    let server: String
    var now: @Sendable () -> Date = { Date() }
    /// The server answers these from its own files.
    var timeout: TimeInterval = 15

    var tracksAtOnce: Int { Self.tracksAtOnce }

    func keeps(_ tracks: KeptTrackChoice) -> Bool { ChoicesWire.Tracks(tracks, now: tracks.at) != nil }

    func keeps(_ language: SubtitleLanguage) -> Bool {
        switch language {
        case .off: return true
        case .language(let code): return ChoicesWire.isALanguageByItself(code)
        }
    }

    func tell(_ choices: Choices, of profile: String) async throws {
        let said = ChoicesWire(choices, now: now())
        // What the contract has no words for is told to nobody.
        guard !said.saysNothing else { return }
        do {
            // What is no id of the contract's is in no address.
            guard Profile.isAnID(profile), (said.tracks?.count ?? 0) <= Self.tracksAtOnce else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            try await ask.tell("/v1/profiles/\(profile)/choices", said, timeout: timeout)
        } catch {
            throw EcranStandings.refusal(error)
        }
    }

    func changed(since mark: String?, of profile: String) async throws -> ChoicesChanged {
        do {
            guard Profile.isAnID(profile) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            // A mark is said back as it came; what is none is not said.
            let since = mark.flatMap { EcranStandings.isAMark($0) ? "?since=\($0)" : nil } ?? ""
            let answer: ChoicesAnswer = try await ask.send("GET", "/v1/profiles/\(profile)/choices\(since)", timeout: timeout)
            guard let choices = answer.said.choices(now: now()) else { throw EcranStandings.Unreadable() }
            return ChoicesChanged(choices: choices, mark: answer.mark, whole: answer.whole)
        } catch is EcranStandings.Unreadable {
            throw Failure.server(ServerAsk.Refusal(status: 200, word: nil))
        } catch {
            throw EcranStandings.refusal(error)
        }
    }
}
