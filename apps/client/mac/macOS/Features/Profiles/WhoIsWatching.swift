import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Who is watching, at the side bar's foot: their picture and their
/// name, and behind the name the profiles of this Mac to choose from,
/// with what adds one, and what changes or removes the one that watches.
/// Whoever is chosen has the library made anew for them: their own
/// "Continue watching", their list, their choices of sound and subtitles.
struct WhoIsWatching: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    @State private var editing: Editing?
    @State private var removing: Profile?

    var body: some View {
        let model = dependencies.profiles
        HStack(spacing: 8) {
            ProfilePicture(name: model.current.name, colour: model.current.colour, picture: model.current.picture)
            Menu(model.current.name) {
                ForEach(model.profiles) { profile in
                    Toggle(profile.name, isOn: Binding(get: { profile.id == model.current.id }, set: { _ in model.choose(profile) }))
                }
                Divider()
                if model.canAdd {
                    Button(phrases.profiles.addProfile) { editing = Editing(.adding) }
                }
                Button(phrases.profiles.changePictureOrName) { editing = Editing(.editing(model.current)) }
                if model.canRemove(model.current) {
                    Button(phrases.common.remove, role: .destructive) { removing = model.current }
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityIdentifier("sidebar.profile")
            .accessibilityLabel(phrases.profiles.profile(model.current.name, watchingNow: true))
        }
        .sheet(item: $editing) { editing in
            ProfileEditSheet(model: dependencies.profileEditModel(editing.purpose)) { self.editing = nil }
        }
        .confirmationDialog(removing.map { phrases.profiles.removeQuestion($0.name) } ?? "", isPresented: isConfirmingRemoval,
                            titleVisibility: .visible) {
            Button(phrases.common.remove, role: .destructive) {
                if let removing { model.remove(removing) }
                removing = nil
            }
            Button(phrases.common.cancel, role: .cancel) { removing = nil }
        } message: {
            Text(phrases.profiles.whatGoesWithIt)
        }
    }

    /// What the sheet of a profile's picture and name is open for.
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
