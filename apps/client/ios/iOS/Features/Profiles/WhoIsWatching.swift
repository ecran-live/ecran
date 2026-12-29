import Domain
import Phrasebook
import Presentation
import SwiftUI

/// Who is watching, as a menu behind `face`: their picture in Home's
/// corner where the library is narrow, the side bar's foot where it is
/// wide. The profiles of this device to choose from, what adds one,
/// what changes or removes the one that watches, and the way to the
/// settings. Whoever is chosen has the library made anew for them:
/// their own "Continue watching", their list, their choices of sound
/// and subtitles.
struct WhoIsWatching<Face: View>: View {
    @Environment(Dependencies.self) private var dependencies
    @Environment(\.phrases) private var phrases
    @Environment(\.openSettings) private var openSettings
    @State private var editing: Editing?
    @State private var removing: Profile?
    @ViewBuilder let face: () -> Face

    var body: some View {
        let model = dependencies.profiles
        Menu {
            ForEach(model.profiles) { profile in
                Button { model.choose(profile) } label: {
                    if profile.id == model.current.id {
                        Label(profile.name, systemImage: "checkmark")
                    } else {
                        Text(profile.name)
                    }
                }
                .accessibilityLabel(phrases.profiles.profile(profile.name, watchingNow: profile.id == model.current.id))
            }
            Divider()
            if model.canAdd {
                Button { editing = Editing(.adding) } label: { Label(phrases.profiles.addProfile, systemImage: "plus") }
            }
            Button { editing = Editing(.editing(model.current)) } label: {
                Label(phrases.profiles.changePictureOrName, systemImage: "person.crop.circle")
            }
            if model.canRemove(model.current) {
                Button(role: .destructive) { removing = model.current } label: { Label(phrases.common.remove, systemImage: "trash") }
            }
            Divider()
            Button { openSettings() } label: {
                Label(AppSection.settings.name(in: phrases.sections), systemImage: AppSection.settings.symbol)
            }
        } label: {
            face()
        }
        // As it is written, whichever way the menu opens: the profiles first.
        .menuOrder(.fixed)
        .accessibilityIdentifier("who.menu")
        .accessibilityLabel(phrases.profiles.profile(model.current.name, watchingNow: true))
        .sheet(item: $editing) { editing in
            ProfileEditSheet(model: dependencies.profileEditModel(editing.purpose)) { self.editing = nil }
                .environment(\.phrases, phrases)
        }
        .confirmationDialog(removing.map { phrases.profiles.removeQuestion($0.name) } ?? "", isPresented: isConfirmingRemoval,
                            titleVisibility: .visible) {
            Button(phrases.common.remove, role: .destructive) {
                if let removing { model.remove(removing) }
                removing = nil
            }
            .accessibilityIdentifier("who.remove.confirm")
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
