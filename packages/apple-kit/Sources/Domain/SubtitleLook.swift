import Foundation

/// How the subtitles are drawn over the picture: what somebody on the
/// sofa can read. It says nothing of which subtitles (`TrackChoice`).
public struct SubtitleLook: Hashable, Sendable {
    public enum Size: String, CaseIterable, Hashable, Sendable {
        case small, medium, large

        /// How tall a line of it is, in the units of a picture 720 high
        /// (the renderer's own; half as much again on a screen 1080 high).
        /// Whatever draws subtitles, or shows what they will look like,
        /// draws from this.
        public var lineHeight: Int {
            switch self {
            case .small: return 36
            case .medium: return 46
            case .large: return 58
            }
        }
    }

    public var size: Size
    /// A dark box behind the words, for a bright picture.
    public var hasBackground: Bool

    public init(size: Size = .medium, hasBackground: Bool = false) {
        self.size = size
        self.hasBackground = hasBackground
    }

    /// Until somebody chooses otherwise.
    public static let standard = SubtitleLook()
}
