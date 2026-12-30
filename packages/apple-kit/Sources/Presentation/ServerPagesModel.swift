import Domain
import Foundation
import Observation
import Phrasebook
import Security

/// A server's own pages, shown by an app: what the page that shows them
/// knows and does. The pages themselves are the server's, and nothing in
/// them is read here.
///
/// **Everything the page is asked is put to the rule** (`PagesRule`): who
/// answers, before anything is sent, and every address a page or a link
/// wants opened. The view that holds the system's web view asks this model
/// and decides nothing.
@MainActor
@Observable
public final class ServerPagesModel {
    public enum State: Equatable, Sendable {
        /// The first page is on its way.
        case opening
        /// A page of the server's shows.
        case shown
        /// None came: this is said in its place, with a way to ask again.
        case failed(String)
    }

    public let pages: ServerPages
    public private(set) var state: State = .opening
    /// How many times the first page was asked for: the view opens it
    /// again whenever this changes.
    public private(set) var asked = 0
    /// How many times the page that shows was asked for again: the view
    /// loads it anew whenever this changes.
    public private(set) var reloads = 0
    /// What the app says over the page that shows, in its own words: a
    /// line about a password manager over the page the server's owner is
    /// made at, where the pages began there. Nil over every other page,
    /// and for good once another page of the server came.
    public var saysOverThePage: String? { state == .shown && makesTheOwner ? overTheOwnersPage : nil }
    /// The pages began where the server's owner is made: the page that
    /// shows them has a way on to the app from there.
    public var beganAtTheOwnersMaking: Bool { pages.ownerIsMadeAt != nil }

    private let rule: PagesRule
    /// Whether whoever answers shows a key: the system's own check of what
    /// it was shown, which whoever made this model knows how to make.
    private let shows: @Sendable (_ key: [UInt8], _ shown: SecTrust) -> Bool
    private let anotherAnswers: @MainActor () -> Void
    private let openOutside: @MainActor (URL) -> Void
    private let phrases: any SettingsPhrases
    private let log: any EventLog
    /// Another key was shown since the pages were last asked for: the
    /// failure that follows it is that, and is said by the app's own page.
    private var metAnother = false
    /// An address was turned away since a page last came: the system says
    /// of it that a page failed, and none did.
    private var turnedAway = false
    private let overTheOwnersPage: String?
    /// The page that shows is the one the server's owner is made at.
    private var makesTheOwner = false
    /// Another page of the server's came since: the owner's making is
    /// behind, whatever address is shown after.
    private var wentOn = false

    /// `overTheOwnersPage`: what the app says over the page the server's
    /// owner is made at, where it says anything. `anotherAnswers`: told that another server answers where this one
    /// did. `openOutside`: hands an address that is no page of the
    /// server's to the system's own browser.
    public init(pages: ServerPages, phrases: any SettingsPhrases, overTheOwnersPage: String? = nil, log: any EventLog,
                shows: @escaping @Sendable (_ key: [UInt8], _ shown: SecTrust) -> Bool,
                anotherAnswers: @escaping @MainActor () -> Void, openOutside: @escaping @MainActor (URL) -> Void) {
        self.pages = pages
        rule = PagesRule(pages)
        self.phrases = phrases
        self.overTheOwnersPage = overTheOwnersPage
        self.log = log
        self.shows = shows
        self.anotherAnswers = anotherAnswers
        self.openOutside = openOutside
        log.note("server pages: opened\(pages.heldTo == nil ? ", the certificate the system's to judge" : ", held to the server's key")")
    }

    /// Who answers, asked before anything is sent to it. Another is sent
    /// nothing, and is said as it is everywhere else in the app.
    public func judge(_ shown: SecTrust) -> PagesRule.Answerer {
        let answerer = rule.answerer { shows($0, shown) }
        if answerer == .another, !metAnother {
            metAnother = true
            log.note("server pages: another server answers at the address; nothing was sent to it")
            anotherAnswers()
        }
        return answerer
    }

    /// Whether an address is opened where the pages are. One that is
    /// somebody else's goes to the system's browser when it was pressed
    /// for, and nowhere otherwise; plain HTTP goes nowhere.
    public func opensHere(_ address: URL?, pressed: Bool) -> Bool {
        switch rule.way(to: address) {
        case .here:
            // What fails from here on is this page's own failure.
            turnedAway = false
            return true
        case .outside:
            turnedAway = true
            if pressed, let address {
                log.note("server pages: a link that leads elsewhere is handed to the system's browser")
                openOutside(address)
            }
            return false
        case .nowhere:
            turnedAway = true
            log.note("server pages: an address that is not the server's own, encrypted, is not opened")
            return false
        }
    }

    /// A page of the server's is drawn. `address`: the one it was drawn
    /// from, which says whether the page is still the one the server's
    /// owner is made at. It is written nowhere: a first page's address
    /// carries the server's word.
    public func came(at address: URL?) {
        turnedAway = false
        makesTheOwner = !wentOn && rule.makesTheOwner(at: address)
        if !makesTheOwner { wentOn = true }
        state = .shown
    }

    /// The system says that no page came. `givenUp`: it was the app, or a
    /// page asked for after it, that ended the asking, and nothing failed.
    /// Where another key was shown, the app's own page says so; where an
    /// address was turned away, the page that shows stays. Nothing is said
    /// here of either.
    public func failed(givenUp: Bool) {
        guard !metAnother, !givenUp else { return }
        guard !turnedAway else {
            turnedAway = false
            return
        }
        log.note("server pages: no page came")
        state = .failed(phrases.serverDoesNotAnswer)
    }

    /// The first page is asked for again, after none came.
    public func again() {
        (metAnother, turnedAway) = (false, false)
        state = .opening
        asked += 1
    }

    /// The page that shows is asked for again.
    public func reload() {
        (metAnother, turnedAway) = (false, false)
        reloads += 1
    }
}
