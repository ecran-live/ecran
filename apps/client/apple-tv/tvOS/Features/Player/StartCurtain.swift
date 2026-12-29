import Domain
import Presentation
import SwiftUI

/// Before the picture: the title's artwork and its name where a title's
/// page has them, what the app is doing in one calm sentence, and a
/// line along the bottom that fills as the start gets ready. The same
/// screen from the press of Play to the first frame, whether the server
/// is still being asked for a version or the file is on its way; and
/// the same place for what could not be played, with what to do.
///
/// The connection's numbers are not among these words: they have a
/// panel of their own in the corner (`ConnectionPanel`), for whoever
/// runs the server.
struct StartCurtain<Below: View>: View {
    enum Kind {
        /// Something is on its way: the line runs.
        case wait
        /// Nothing is: the sentence is a headline, and no line.
        case message
    }

    let content: StartCurtainContent
    var kind = Kind.wait
    var showsConnection = false
    /// Nothing of what is under it shows through: a picture that froze.
    var covers = false
    /// Under the words: what can be pressed, or a failure's small print.
    @ViewBuilder var below: () -> Below

    var body: some View {
        ZStack {
            if covers { Brand.ground.ignoresSafeArea() }
            if let backdrop = content.title?.backdrop { Backdrop(url: backdrop, clearUntil: 0.72) }
            // The words stand on the dark side, as on a title's page.
            LinearGradient(stops: [.init(color: .black.opacity(0.78), location: 0), .init(color: .black.opacity(0.1), location: 0.62)],
                           startPoint: .leading, endPoint: .trailing)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                name
                words
                    .padding(.top, 26)
                below()
            }
            .frame(maxWidth: 1000, alignment: .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(.horizontal, Layout.gutter)
            .padding(.bottom, Self.wordsFromBottom)
            if kind == .wait {
                StartBar(fraction: content.progress)
                    .frame(height: 6)
                    .padding(.horizontal, Layout.gutter)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 84)
            }
            if showsConnection, !content.connection.isEmpty {
                ConnectionPanel(facts: content.connection)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.horizontal, Layout.gutter)
                    .padding(.bottom, Self.wordsFromBottom)
            }
        }
    }

    /// The words and the panel stand on one line, clear of the line
    /// that fills.
    private static var wordsFromBottom: CGFloat { 130 }

    @ViewBuilder
    private var name: some View {
        if let title = content.title {
            TitleLogo(title: title)
            if let line = content.episodeLine {
                Text(line)
                    .font(.system(size: 29, weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
        } else {
            Text(content.heading)
                .font(.system(size: 44, weight: .bold))
                .lineLimit(2)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(content.status ?? " ")
                .font(kind == .wait ? .system(size: 31, weight: .semibold) : .system(size: 38, weight: .bold))
                .accessibilityIdentifier("player.status")
            // A wait keeps the second sentence's place, so that nothing
            // moves when it comes.
            if kind == .wait || content.patience != nil {
                Text(content.patience ?? " ")
                    .font(.system(size: kind == .wait ? 25 : 27))
                    .foregroundStyle(.white.opacity(kind == .wait ? 0.65 : 0.8))
            }
        }
        .multilineTextAlignment(.leading)
    }
}

extension StartCurtain where Below == EmptyView {
    init(content: StartCurtainContent, kind: Kind = .wait, showsConnection: Bool = false, covers: Bool = false) {
        self.init(content: content, kind: kind, showsConnection: showsConnection, covers: covers) { EmptyView() }
    }
}

/// What a `StartCurtain` says, and of what.
struct StartCurtainContent {
    var title: Title?
    var heading: String
    var episodeLine: String?
    /// The sentence: what is happening, or what went wrong.
    var status: String?
    /// A second, quieter one: that a start is taking long; what to
    /// do about a failure.
    var patience: String?
    /// How far the start has got, 0 to 1; nil: nothing measured.
    var progress: Double?
    var connection: [ConnectionFact] = []
}

/// A slim line that fills as something gets ready. While there is
/// nothing to measure, a piece of it runs along: a wait with no
/// number, never a number made up.
struct StartBar: View {
    /// 0 to 1; nil: not known.
    let fraction: Double?

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                if let fraction {
                    Capsule().fill(Brand.accent)
                        .frame(width: max(geometry.size.height, width * min(1, max(0, fraction))))
                        .animation(.easeOut(duration: 0.6), value: fraction)
                } else {
                    // Moved by the clock: nothing here is animated
                    // implicitly, so the line stays where the layout puts it.
                    TimelineView(.animation) { context in
                        let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.8) / 1.8
                        Capsule().fill(Brand.accent)
                            .frame(width: width * 0.24)
                            .offset(x: width * 1.24 * turn - width * 0.24)
                    }
                }
            }
            .clipShape(Capsule())
        }
    }
}
