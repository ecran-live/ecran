import Domain
import Presentation
import SwiftUI

/// A profile's picture and its name: for a new one, or to change one.
/// Both are chosen from what the app offers, so nobody has to type; a
/// new profile opens with both already given, the focus on Save.
///
/// Who it will be stands in the middle, over Save. The pictures are to
/// its left and the names to its right, so from Save the remote goes
/// left for another picture and right for another name, and from either
/// the way back to Save is towards the middle. (Save used to be the
/// last thing of one long column: from it only up did anything, nine
/// presses to the pictures.) Somebody who wants a name of their own
/// types it under the names. Menu leaves the page with nothing changed.
struct ProfileEditPage: View {
    @Environment(\.phrases) private var phrases
    /// The page is done: with the profile that was added, if one was.
    let onDone: (Profile?) -> Void

    @State private var model: ProfileEditModel
    @State private var typed = ""

    private enum Field: Hashable {
        /// "": the letter.
        case picture(String)
        case name(String)
        case typed, save
    }

    @FocusState private var focus: Field?

    init(model: ProfileEditModel, onDone: @escaping (Profile?) -> Void) {
        _model = State(initialValue: model)
        self.onDone = onDone
    }

    private static let pictureSize: CGFloat = 96
    private static let pictures = Array(repeating: GridItem(.fixed(pictureSize), spacing: 22), count: 5)
    private static let names = Array(repeating: GridItem(.fixed(206), spacing: 12), count: 3)

    var body: some View {
        HStack(alignment: .center, spacing: 56) {
            VStack(alignment: .leading, spacing: 18) {
                label(phrases.profiles.picture)
                LazyVGrid(columns: Self.pictures, alignment: .leading, spacing: 22) {
                    pictureButton(nil)
                    ForEach(model.avatars) { pictureButton($0.id) }
                }
            }
            .focusSection()
            who
                .focusSection()
            VStack(alignment: .leading, spacing: 18) {
                label(phrases.profiles.name)
                LazyVGrid(columns: Self.names, alignment: .leading, spacing: 10) {
                    ForEach(model.names, id: \.self) { name in
                        Button(name) {
                            typed = ""
                            model.choose(name: name)
                        }
                        .buttonStyle(NameStyle(isChosen: name == model.name))
                        .focused($focus, equals: .name(name))
                        .accessibilityLabel(phrases.profiles.name(name, chosen: name == model.name))
                    }
                }
                TextField(phrases.profiles.orTypeAName, text: Binding(get: { typed }, set: { text in
                    typed = text
                    if !text.isEmpty { model.type(name: text) }
                }))
                .textContentType(.givenName)
                .autocorrectionDisabled()
                .focused($focus, equals: .typed)
                .accessibilityIdentifier("profiles.name")
                .frame(width: 642)
            }
            .focusSection()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Brand.ground.ignoresSafeArea())
        .defaultFocus($focus, start)
        .onAppear { focus = start }
    }

    /// A new profile is one press from made; one being changed starts
    /// on its picture.
    private var start: Field {
        if case .adding = model.purpose { return .save }
        return .picture(model.picture ?? "")
    }

    /// Who it will be: the picture and the name as they stand, and the
    /// page's one button under them. Menu is the way out, as everywhere.
    private var who: some View {
        VStack(spacing: 20) {
            ProfilePicture(name: model.name, colour: model.colour, picture: model.picture, size: 280)
            Text(model.name.isEmpty ? " " : model.name)
                .font(.system(size: 44, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("profiles.edit.name")
            Text(model.heading)
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
                .accessibilityIdentifier("profiles.edit.heading")
            Button(phrases.profiles.save, action: save)
                .buttonStyle(PillButtonStyle(prominent: true))
                .disabled(!model.canSave)
                .focused($focus, equals: .save)
                .padding(.top, 18)
            Text(model.refusal ?? phrases.profiles.menuGoesBackWithoutSaving)
                .font(.system(size: 22))
                .foregroundStyle(model.refusal == nil ? Color.white.opacity(0.5) : Color.red)
                .multilineTextAlignment(.center)
                .frame(height: 60, alignment: .top)
                .accessibilityIdentifier("profiles.refusal")
        }
        .frame(width: 380)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 25, weight: .semibold))
            .foregroundStyle(Brand.accent)
    }

    private func pictureButton(_ id: String?) -> some View {
        Button { model.choose(picture: id) } label: {
            ProfilePicture(name: model.name, colour: model.colour, picture: id, size: Self.pictureSize)
        }
        .buttonStyle(PictureStyle(isChosen: model.picture == id))
        .focused($focus, equals: .picture(id ?? ""))
        .accessibilityLabel(phrases.profiles.picture(id, chosen: model.picture == id))
    }

    private func save() {
        guard let profile = model.save() else { return }
        if case .adding = model.purpose { onDone(profile) } else { onDone(nil) }
    }
}

/// A picture to choose: a white ring under the focus, a violet one on
/// the one that is chosen.
private struct PictureStyle: ButtonStyle {
    let isChosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        Picture(configuration: configuration, isChosen: isChosen)
    }

    private struct Picture: View {
        let configuration: Configuration
        let isChosen: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .padding(7)
                .overlay {
                    Circle().strokeBorder(isFocused ? Color.white : Brand.accent, lineWidth: isFocused ? 5 : (isChosen ? 4 : 0))
                }
                .padding(-7)
                .scaleEffect(isFocused ? (configuration.isPressed ? 1.08 : 1.16) : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}

/// A name to choose: as wide as its place in the grid, bright under the
/// focus, marked when it is the name that stands.
private struct NameStyle: ButtonStyle {
    let isChosen: Bool

    func makeBody(configuration: Configuration) -> some View {
        Name(configuration: configuration, isChosen: isChosen)
    }

    private struct Name: View {
        let configuration: Configuration
        let isChosen: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .font(.system(size: 24, weight: isChosen ? .bold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(isFocused ? Color.black : Color.white.opacity(isChosen ? 1 : 0.8))
                .background(isFocused ? Color.white : (isChosen ? Brand.accent.opacity(0.55) : Color.white.opacity(0.08)),
                            in: RoundedRectangle(cornerRadius: 12))
                .scaleEffect(isFocused ? 1.05 : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}
