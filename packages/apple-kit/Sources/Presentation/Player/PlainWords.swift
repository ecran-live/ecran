import Foundation
import Phrasebook

/// The downloader's and the server's words, as the sofa hears them. The
/// screen still says truthfully what it waits on; it says it
/// the way a person would. The exact words stay in the log and in the
/// small print.
enum PlainWords {
    /// "the link", "the sources", "a trickle (270 B/s; the server answers)",
    /// … as a sentence.
    static func waiting(on what: String, in player: any PlayerPhrases = Phrasebook.english.player) -> String {
        // The server's own word, where it gave one.
        if what.contains("\"not-yet\"") { return player.versionNotThereYet }
        if what.contains("\"busy\"") { return player.tooManyPlays }
        if what.hasPrefix("checking") { return player.checkingTheConnection }
        if what.hasPrefix("the link or the sources") { return player.waitingForTheServer }
        if what.hasPrefix("the link") { return player.connectionDropped }
        if what.hasPrefix("the sources") { return player.serverStillFetching }
        if what.hasPrefix("a trickle") { return player.connectionVerySlow }
        if what.hasPrefix("the server") { return player.serverNotSending }
        return player.waitingOn(what)
    }

    /// A start that has taken longer than a start does.
    static let takingLonger = Phrasebook.english.player.takingLonger

    /// A version that has delivered nothing in its time, on the screen
    /// of a play that stays on it (somebody chose it by hand).
    static let notStarting = Phrasebook.english.player.notStarting
    /// The same, where the app took the version and now takes another.
    static let tryingAnother = Phrasebook.english.player.tryingAnother

    /// Why a play could not go on, in a sentence that says what to do.
    /// `sentence` is the engine's own, which the screen keeps as small
    /// print. A refusal of the server's own is said in the server's
    /// words, before any of the app's is tried.
    static func failure(_ sentence: String, in phrases: Phrasebook = .english) -> String {
        if let ofTheServer = phrases.server?.failure(sentence) { return ofTheServer }
        let player = phrases.player
        if sentence.contains("no longer knows this row") { return player.versionExpired }
        // Before the line below, which it comes with in the middle of a film.
        if sentence.contains("\"guest-over\"") { return phrases.failures.sentence(.guestOver, from: .server) }
        if sentence.contains("could not be asked for this file again") { return player.fileNotListedAgain }
        if sentence.contains("said \"refused\"") { return player.versionRefused }
        if sentence.contains("said \"ended\"") || sentence.contains("HTTP 404") || sentence.contains("HTTP 410") { return player.serverNoLongerHasIt }
        if sentence.contains("HTTP 401") || sentence.contains("HTTP 403") { return player.serverRefused }
        if sentence.contains("cannot be kept") || sentence.contains("cannot write") { return player.noRoom }
        // Said only after the file was opened again where it stopped,
        // and stopped there again: it is the file.
        if sentence.contains("gave up on the stream") { return player.stopsBeforeItsEnd }
        return player.versionNotPlayed
    }
}
