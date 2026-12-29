import Domain
import Presentation
import SwiftUI

/// "Who's watching?": the profiles of this Apple TV as a row of
/// pictures. A press chooses one; holding one offers to change its
/// picture and name or to remove it; the last card adds another. It is the last tab: the app
/// never starts on it (it goes on as whoever watched last).
struct ProfilesPage: View {
    @Environment(\.phrases) private var phrases
    /// Somebody was chosen, also the one already watching.
    var onChosen: () -> Void

    @Environment(Dependencies.self) private var dependencies
    @State private var editing: Editing?
    @State private var removing: Profile?
    @FocusState private var focus: String?

    var body: some View {
        let model = dependencies.profiles
        VStack(spacing: 56) {
            Text(phrases.profiles.whosWatching)
                .font(.system(size: 58, weight: .heavy))
                .accessibilityIdentifier("profiles.heading")
            HStack(alignment: .top, spacing: 44) {
                ForEach(model.profiles) { profile in
                    Button {
                        model.choose(profile)
                        onChosen()
                    } label: {
                        ProfileCard(profile: profile, isWatching: profile.id == model.current.id)
                    }
                    .buttonStyle(ProfileButtonStyle())
                    .focused($focus, equals: profile.id)
                    .contextMenu {
                        Button(phrases.profiles.changePictureOrName) { editing = Editing(.editing(profile)) }
                        if model.canRemove(profile) {
                            Button(phrases.common.remove, role: .destructive) { removing = profile }
                        }
                    }
                    .accessibilityLabel(phrases.profiles.profile(profile.name, watchingNow: profile.id == model.current.id))
                }
                if model.canAdd {
                    Button { editing = Editing(.adding) } label: { ProfileCard(profile: nil, isWatching: false) }
                        .buttonStyle(ProfileButtonStyle())
                        .focused($focus, equals: Self.addCard)
                        .accessibilityLabel(phrases.profiles.addProfile)
                }
            }
            .focusSection()
            Text(model.profiles.count == 1
                ? phrases.profiles.everybodySharesOne
                : phrases.profiles.holdToChange)
                .font(.system(size: 25))
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 1000)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
        // Also when the remote comes down from the tabs: on whoever is
        // watching, not on the card nearest to the tab.
        .defaultFocus($focus, model.current.id, priority: .userInitiated)
        .fullScreenCover(item: $editing) { editing in
            ProfileEditPage(model: dependencies.profileEditModel(editing.purpose)) { added in
                self.editing = nil
                guard let added else { return }
                // The new card takes the focus. Asked until it holds,
                // for two seconds: while the page closes the system
                // gives the focus back to the card it was opened from,
                // and drops a request made meanwhile.
                Task { @MainActor in
                    for _ in 0..<10 where focus != added.id {
                        focus = added.id
                        try? await Task.sleep(for: .milliseconds(200))
                    }
                }
            }
        }
        .confirmationDialog(removing.map { phrases.profiles.removeQuestion($0.name) } ?? "", isPresented: isConfirmingRemoval, titleVisibility: .visible) {
            Button(phrases.common.remove, role: .destructive) {
                if let removing { model.remove(removing) }
                removing = nil
            }
            Button(phrases.common.cancel, role: .cancel) { removing = nil }
        } message: {
            Text(phrases.profiles.whatGoesWithIt)
        }
    }

    private static let addCard = "profiles.add"

    /// What the page of a profile's picture and name is open for.
    private struct Editing: Identifiable {
        let purpose: ProfileEditModel.Purpose

        init(_ purpose: ProfileEditModel.Purpose) {
            self.purpose = purpose
        }

        var id: String {
            switch purpose {
            case .adding: return "adding"
            case .editing(let profile): return profile.id
            }
        }
    }

    private var isConfirmingRemoval: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
    }
}

/// A profile's card: its picture and its name, and whether it is the
/// one watching.
private struct ProfileCard: View {
    @Environment(\.phrases) private var phrases
    /// Nil: the card that adds one.
    let profile: Profile?
    let isWatching: Bool

    var body: some View {
        VStack(spacing: 20) {
            if let profile {
                ProfilePicture(name: profile.name, colour: profile.colour, picture: profile.picture)
            } else {
                ZStack {
                    Circle().fill(.white.opacity(0.1))
                    Image(systemName: "plus")
                        .font(.system(size: 70, weight: .semibold))
                }
                .frame(width: Layout.profile, height: Layout.profile)
            }
            Text(profile?.name ?? phrases.profiles.addProfile)
                .font(.system(size: 29, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(phrases.profiles.watchingNow)
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(Brand.accent)
                .opacity(isWatching ? 1 : 0)
        }
        .frame(width: Layout.profile + 40)
    }
}

/// A profile's card under the focus: larger, with a white ring around
/// its picture's place.
private struct ProfileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Card(configuration: configuration)
    }

    private struct Card: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .overlay(alignment: .top) {
                    Circle()
                        .strokeBorder(.white, lineWidth: isFocused ? 6 : 0)
                        .frame(width: Layout.profile + 20, height: Layout.profile + 20)
                        .offset(y: -10)
                }
                .foregroundStyle(.white.opacity(isFocused ? 1 : 0.7))
                .scaleEffect(isFocused ? (configuration.isPressed ? 1.04 : 1.1) : 1)
                .animation(.easeOut(duration: 0.18), value: isFocused)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
        }
    }
}
