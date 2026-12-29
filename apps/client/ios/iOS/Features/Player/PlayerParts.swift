import Domain
import Presentation
import UIKit

/// What the player's page is made from: its model, the surface its
/// engine draws into, and how that surface is told to fill the screen
/// or to show the film whole. The page never learns which engine that is.
struct PlayerParts {
    /// What it plays: the page that owns the play names it when the
    /// version has to be changed.
    let request: PlaybackRequest
    let model: PlayerModel
    let surface: UIViewController
    /// True: the film covers the screen. What was drawn is placed anew,
    /// and the engine is told nothing.
    let fill: @MainActor (Bool) -> Void
}
