import Domain
import Phrasebook
import Presentation
import SwiftUI

/// The sheet where a profile gets its picture and its name: a new one,
/// or one that is changed. Nobody has to type: a new profile opens with
/// a picture and that picture's name already given, and "Save" makes
/// it. Another picture brings its own name along, until a name was
/// chosen from the ones offered or typed: then the name stays.
struct ProfileEditSheet: View {
    @Environment(\.phrases) private var phrases
    /// The sheet is done with: saved, or left.
    let done: () -> Void
    @State private var model: ProfileEditModel
    /// What the field holds: a name typed, where one was.
    @State private var typed = ""

    init(model: ProfileEditModel, done: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.done = done
    }

    private static let pictures = [GridItem(.adaptive(minimum: 52, maximum: 52), spacing: 10)]
    private static let names = [GridItem(.adaptive(minimum: 130), spacing: 8)]

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 12) {
                    who
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 6)
                    label(phrases.profiles.picture)
                    LazyVGrid(columns: Self.pictures, alignment: .leading, spacing: 10) {
                        pictureButton(nil)
                        ForEach(model.avatars) { pictureButton($0.id) }
                    }
                    label(phrases.profiles.name)
                        .padding(.top, 8)
                    LazyVGrid(columns: Self.names, alignment: .leading, spacing: 8) {
                        ForEach(model.names, id: \.self) { name in
                            Button {
                                typed = ""
                                model.choose(name: name)
                            } label: {
                                Text(name)
                                    .font(.subheadline.weight(.medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity, minHeight: 38)
                                    .foregroundStyle(name == model.name ? Color.black : Color.white)
                                    .background(name == model.name ? AnyShapeStyle(Color.white) : AnyShapeStyle(.white.opacity(0.08)),
                                                in: RoundedRectangle(cornerRadius: Layout.corner))
                                    .contentShape(RoundedRectangle(cornerRadius: Layout.corner))
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("profiles.offered")
                            .accessibilityLabel(phrases.profiles.name(name, chosen: name == model.name))
                        }
                    }
                    TextField(phrases.profiles.orTypeAName, text: Binding(get: { typed }, set: { text in
                        typed = text
                        if !text.isEmpty { model.type(name: text) }
                    }))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .accessibilityIdentifier("profiles.name")
                    Text(model.refusal ?? " ")
                        .font(.callout)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("profiles.refusal")
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Brand.ground.ignoresSafeArea())
            .navigationTitle(model.heading)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Brand.ground, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(phrases.common.cancel, action: done)
                        .accessibilityIdentifier("profiles.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(phrases.profiles.save, action: save)
                        .disabled(!model.canSave)
                        .accessibilityIdentifier("profiles.save")
                }
            }
        }
        .tint(Brand.accent)
        .preferredColorScheme(.dark)
    }

    /// The profile as it will be: its picture and its name.
    private var who: some View {
        VStack(spacing: 10) {
            ProfilePicture(name: model.name, colour: model.colour, picture: model.picture, size: 96)
            Text(model.name.isEmpty ? " " : model.name)
                .font(.title3.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("profiles.edit.name")
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.callout.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    /// `id`: one of the pictures; nil: the first letter of the name.
    private func pictureButton(_ id: String?) -> some View {
        Button { model.choose(picture: id) } label: {
            ProfilePicture(name: model.name, colour: model.colour, picture: id, size: 46)
                .padding(3)
                .overlay { Circle().strokeBorder(Brand.accent, lineWidth: model.picture == id ? 3 : 0) }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("profiles.picture")
        .accessibilityLabel(phrases.profiles.picture(id, chosen: model.picture == id))
    }

    private func save() {
        if model.save() != nil { done() }
    }
}
