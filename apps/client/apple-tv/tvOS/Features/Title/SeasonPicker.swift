import Domain
import Presentation
import SwiftUI

/// The seasons as a row of chips; a series can have thirty.
struct SeasonPicker: View {
    @Environment(\.phrases) private var phrases
    let seasons: [Season]
    let selected: Int
    let select: (Int) -> Void
    /// A chip took the focus.
    var onFocus: () -> Void = {}

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(seasons) { season in
                        Button(season.label(in: phrases.title)) { select(season.number) }
                            .buttonStyle(ChipButtonStyle(isSelected: season.number == selected, onFocus: onFocus))
                            .id(season.number)
                    }
                }
                .padding(.vertical, 14)
                .padding(.horizontal, Layout.gutter)
            }
            .scrollClipDisabled()
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
        }
        .focusSection()
    }
}
