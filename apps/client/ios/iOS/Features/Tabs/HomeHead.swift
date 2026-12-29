import Phrasebook
import Presentation
import SwiftUI

/// What stands over the top of a browse page where there is no side
/// bar: the brand's word, the picture of whoever is watching, and under
/// them the three kinds as chips. A chip opens its kind's page; the one
/// that is open is filled and has a cross, which leads back to Home.
/// The picture is a button: behind it, who is watching to choose, and
/// the way to the settings (`WhoIsWatching`).
struct HomeHead: View {
    @Binding var open: LibraryEntry
    @Environment(\.phrases) private var phrases
    @Environment(Dependencies.self) private var dependencies

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                BrandWord()
                    .fill(.white)
                    .frame(width: 19 * BrandWord.proportion, height: 19)
                    .accessibilityLabel("Ecran")
                    .clearOfTheWindowsButtons(from: 16)
                Spacer(minLength: 0)
                WhoIsWatching {
                    let current = dependencies.profiles.current
                    ProfilePicture(name: current.name, colour: current.colour, picture: current.picture, size: 32)
                        // A finger's room around a small picture.
                        .padding(6)
                        .contentShape(Rectangle())
                }
                .padding(-6)
            }
            HStack(spacing: 7) {
                ForEach(LibraryEntry.kinds, id: \.self) { kind in
                    chip(kind)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private func chip(_ kind: AppSection) -> some View {
        let isOpen = open == .section(kind)
        return Button {
            open = .section(isOpen ? .home : kind)
        } label: {
            HStack(spacing: 6) {
                Text(kind.name(in: phrases.sections))
                if isOpen { Image(systemName: "xmark").font(.caption2.weight(.bold)) }
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 13)
            .frame(height: 32)
            .foregroundStyle(isOpen ? Color.black : Color.white)
            .background(isOpen ? AnyShapeStyle(Color.white) : AnyShapeStyle(Brand.ground.opacity(0.35)), in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(isOpen ? 0 : 0.4)) }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.kind")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}
