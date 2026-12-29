import Foundation

/// What a play does when the app is no longer in front: the Apple TV's
/// home screen, another app, the box put to sleep.
///
/// At first it did nothing, and a log showed what
/// follows from that: the app is frozen with the play running, the
/// sound has no output, and when the app runs again the play goes on
/// from the same moment into a picture decoder that fails. So the play
/// is paused as the app goes, and stands paused when somebody comes
/// back to it: nothing plays that nobody sees.
///
/// Only the going into the background is this. An overlay of the
/// system's over an app that stays in front (its Control Centre, Siri)
/// makes the app inactive and no more: the picture is still seen, and
/// plays on.
enum LeavingTheApp: Equatable {
    /// The picture was moving: it is paused where it is.
    case pauses
    /// The picture has not come yet: the start may get ready while
    /// the app still runs, but nothing is set playing until the app is
    /// in front again; then it goes on as it would have.
    case waitsAtItsStart
    /// Nothing is done, and why, for the log.
    case nothing(String)

    /// `pauseAsked`: somebody's own pause is on already, or is kept
    /// for when the start is over.
    static func verdict(failed: Bool, atEnd: Bool, startIsOver: Bool, pauseAsked: Bool) -> LeavingTheApp {
        if failed { return .nothing("the play had failed") }
        if atEnd { return .nothing("the file was at its end") }
        if pauseAsked { return .nothing("the play was paused already") }
        return startIsOver ? .pauses : .waitsAtItsStart
    }
}
