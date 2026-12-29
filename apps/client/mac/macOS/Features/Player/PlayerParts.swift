import AppKit
import Domain
import Presentation

/// What the player's page is made from: its model, and the surface its
/// engine draws into. The page never learns which engine that is.
struct PlayerParts {
    /// What it plays: the page that owns the play names it when the
    /// version has to be changed.
    let request: PlaybackRequest
    let model: PlayerModel
    let surface: NSViewController
}
