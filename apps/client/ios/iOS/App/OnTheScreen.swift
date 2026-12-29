import Presentation
import SwiftUI
import UIKit

/// What the app's one window shows, for the menus to act on: each is
/// handed here by the page that shows it, while it has a use, and is
/// nil otherwise, which dims the menu's item.
///
/// A value is a binding or a model: it stays the same while nothing
/// changed. **The app has one window**, so what it shows is kept once,
/// by the root. A Mac's menus read the same through the window's
/// focused values; on these devices those did not reach a menu while
/// the library had the screen and nothing in it had the keys, and an
/// item was dimmed that had a use.
@MainActor
@Observable
final class OnTheScreen {
    /// What the library has open: there while the library has the
    /// screen, and no play.
    var libraryEntry: Binding<LibraryEntry>?
    /// Whether the search is asked for.
    var asksForSearch: Binding<Bool>?
    /// The pages open over a section's own, for the way back to take
    /// the last one away: there while there is one.
    var openPages: Binding<[Route]>?
    /// Whether the settings are open: not there under a play, where
    /// they are not reached.
    var opensSettings: Binding<Bool>?
    /// The play that has the screen.
    var player: PlayerModel?
    /// Whether the versions of what plays are listed over it.
    var asksForVersions: Binding<Bool>?
    /// Whether the film that plays covers the screen.
    var fillsTheScreen: Binding<Bool>?
    /// Whether the play was asked to be left, as Esc asks: its page
    /// takes the word and decides what it means now.
    var asksToLeave: Binding<Bool>?

    /// What the play's menu offers now (`PlayMenu`), as its page last
    /// said it: the page says it again when it changes, and not at
    /// every second of a play.
    private(set) var playMenu: PlayMenu?

    /// Counts what changed here. **The app's own body reads it**
    /// (`EcranApp`), and so is drawn again, its menus with it: a menu's
    /// items are not drawn again by themselves when a value they read
    /// changes, and an item would stay dimmed that has a use.
    private(set) var changes = 0

    /// Which view handed each: a page that goes takes away only what
    /// is its own, not what the page after it has handed already.
    @ObservationIgnored fileprivate var hands: [AnyKeyPath: UUID] = [:]

    /// The play's page says what its menu offers now. It is read only
    /// while a play has the screen, so a page that goes takes nothing back.
    func offers(_ menu: PlayMenu) {
        guard menu != playMenu else { return }
        playMenu = menu
        changed()
    }

    /// Something a menu reads is another: the film fills the screen now.
    func changed() {
        changes += 1
        UIMenuSystem.main.setNeedsRebuild()
    }
}

private struct HandsTheMenus<Value>: ViewModifier {
    @Environment(Dependencies.self) private var dependencies
    let path: ReferenceWritableKeyPath<OnTheScreen, Value?>
    let value: Value?
    @State private var hand = UUID()

    func body(content: Content) -> some View {
        content
            .onChange(of: value != nil, initial: true) { _, isThere in
                if isThere { give() } else { takeBack() }
            }
            .onDisappear(perform: takeBack)
    }

    private func give() {
        let screen = dependencies.onTheScreen
        screen[keyPath: path] = value
        screen.hands[path] = hand
        screen.changed()
    }

    private func takeBack() {
        let screen = dependencies.onTheScreen
        guard screen.hands[path] == hand else { return }
        screen[keyPath: path] = nil
        screen.hands[path] = nil
        screen.changed()
    }
}

extension View {
    /// Hands the menus a value of what this view shows, while it is
    /// not nil and the view is there.
    func handsTheMenus<Value>(_ path: ReferenceWritableKeyPath<OnTheScreen, Value?>, _ value: Value?) -> some View {
        modifier(HandsTheMenus(path: path, value: value))
    }
}
