import Domain
import Presentation
import SwiftUI

/// The app's sections down the left edge of a browse page, where the
/// tabs are out of reach (`BrowseModel.showsSideBar`): a column of their
/// symbols, one press to the left of any row's first card. Under the
/// focus it opens to their names. A press opens a section, or, on the
/// page's own, goes back to the page's top; right or Menu gives the
/// focus back to the card it came from.
struct SideBar: View {
    @Environment(\.phrases) private var phrases
    /// The section of the page it stands on.
    let current: AppSection
    /// Who is watching, where the Apple TV has more than one profile.
    let viewer: Profile?
    let focus: FocusState<AppSection?>.Binding
    let press: (AppSection) -> Void
    /// Back to the rows.
    let leave: () -> Void

    /// Open: one of its entries has the focus, and the names show.
    private var isOpen: Bool { focus.wrappedValue != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(AppSection.allCases, id: \.self) { section in
                Button { press(section) } label: {
                    HStack(spacing: 6) {
                        picture(of: section)
                            .frame(width: Self.cell, height: Self.cell)
                        if isOpen {
                            Text(name(of: section))
                                .font(.system(size: 29, weight: .semibold))
                                .lineLimit(1)
                                .transition(.opacity)
                        }
                    }
                }
                .buttonStyle(EntryStyle(isCurrent: section == current, isOpen: isOpen))
                .focused(focus, equals: section)
                .accessibilityLabel(phrases.sections.sideBar(name(of: section)))
                .accessibilityValue(section == current ? phrases.sections.thisPage : "")
            }
        }
        .padding(.leading, (Layout.gutter - Self.cell) / 2)
        .frame(width: isOpen ? Self.openWidth : Layout.gutter, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(alignment: .leading) { shade }
        .focusSection()
        .defaultFocus(focus, current, priority: .userInitiated)
        .onMoveCommand { direction in
            if direction == .right { leave() }
        }
        .onExitCommand(perform: leave)
        .animation(.easeOut(duration: 0.2), value: isOpen)
        // At the screen's own edge, in the page's gutter: a view of a
        // fixed width is not moved out of the safe area by itself.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .ignoresSafeArea()
    }

    /// The ground under it, so that a row's posters pass under the
    /// symbols and not through them, and nothing of the page reads
    /// through the names: solid as far as the bar goes, then fading out.
    private var shade: some View {
        let width = isOpen ? Self.openWidth + 220 : Layout.gutter + 60
        let solid = isOpen ? Self.openWidth / width : 0.3
        return LinearGradient(stops: [.init(color: Brand.ground.opacity(isOpen ? 1 : 0.9), location: 0),
                                      .init(color: Brand.ground.opacity(isOpen ? 0.98 : 0.75), location: solid),
                                      .init(color: .clear, location: 1)],
                              startPoint: .leading, endPoint: .trailing)
            .frame(width: width)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func picture(of section: AppSection) -> some View {
        if section == .profiles, let viewer {
            ProfilePicture(name: viewer.name, colour: viewer.colour, picture: viewer.picture, size: 40)
        } else {
            Image(systemName: section.symbol)
                .font(.system(size: 27, weight: .semibold))
        }
    }

    private func name(of section: AppSection) -> String {
        if section == .profiles, let viewer { return viewer.name }
        return section.name(in: phrases.sections)
    }

    /// A symbol's square: the bar is as wide as the page's gutter, and
    /// the square sits in the middle of it.
    private static let cell: CGFloat = 56
    private static let openWidth: CGFloat = 330

    /// One entry: bright and solid under the focus, as the app's other
    /// buttons are; the page's own marked while the focus is elsewhere.
    private struct EntryStyle: ButtonStyle {
        let isCurrent: Bool
        let isOpen: Bool

        func makeBody(configuration: Configuration) -> some View {
            Entry(configuration: configuration, isCurrent: isCurrent, isOpen: isOpen)
        }

        private struct Entry: View {
            let configuration: Configuration
            let isCurrent: Bool
            let isOpen: Bool
            @Environment(\.isFocused) private var isFocused

            var body: some View {
                configuration.label
                    .foregroundStyle(isFocused ? Color.black : Color.white.opacity(isCurrent ? 1 : (isOpen ? 0.8 : 0.55)))
                    .padding(.trailing, isOpen ? 22 : 0)
                    .frame(width: isOpen ? SideBar.openWidth - 40 : SideBar.cell, height: SideBar.cell, alignment: .leading)
                    .background(ground, in: RoundedRectangle(cornerRadius: 14))
                    .scaleEffect(isFocused ? (configuration.isPressed ? 1.0 : 1.04) : 1, anchor: .leading)
                    .shadow(color: .black.opacity(isFocused ? 0.5 : 0), radius: 14, y: 8)
                    .animation(.easeOut(duration: 0.15), value: isFocused)
            }

            private var ground: Color {
                if isFocused { return .white }
                return isCurrent ? .white.opacity(0.16) : .clear
            }
        }
    }
}
