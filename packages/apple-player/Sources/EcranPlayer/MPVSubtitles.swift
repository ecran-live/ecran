import Domain
import Libmpv

extension MPVCore {
    /// How mpv draws the subtitles it renders itself (text ones; a
    /// file's picture subtitles come as they are). Sizes are mpv's: of a
    /// picture 720 high, whatever the screen.
    func draw(subtitles look: SubtitleLook) {
        set("sub-font-size", to: String(Self.fontSize[look.size] ?? 46))
        // A box behind all the lines, or an outline with a soft shadow.
        set("sub-border-style", to: look.hasBackground ? "background-box" : "outline-and-shadow")
        set("sub-back-color", to: look.hasBackground ? "0.0/0.0/0.0/0.72" : "0.0/0.0/0.0/0.0")
    }

    /// Up, clear of the bar the player puts over the bottom of the
    /// picture (its line, its small print and its row of buttons), and
    /// back to where they belong (`sub-pos`, in percent of the picture's
    /// height).
    func liftSubtitles(_ lifted: Bool) {
        set("sub-pos", to: lifted ? "74" : "100")
    }

    private static let fontSize: [SubtitleLook.Size: Int] = [.small: 36, .medium: 46, .large: 58]
}
