import Foundation

/// The range of light a picture was made in: the standard one every TV
/// set shows, or one of the wider ones a newer set has a mode of its
/// own for.
public enum VideoRange: String, Equatable, Sendable, CaseIterable {
    case standard
    case hdr10
    case hlg
    case dolbyVision
}

/// What a file's picture is, as far as a TV set has modes for it: how
/// many pictures a second it holds, and in which range of light. The
/// engine says it once it has decoded the file's first picture.
public struct VideoFormat: Equatable, Sendable {
    /// As the file's header says it: 23.976 (24000/1001), 25, 59.94.
    /// Nil where the header says none.
    public let framesPerSecond: Double?
    public let range: VideoRange
    /// The picture's size in the file, where it is known.
    public let width: Int?
    public let height: Int?
    /// The picture's shape as it is shown, its width over its height,
    /// where the engine says it: a file may hold a picture whose points
    /// are not square, and is then shown in another shape than its
    /// size in the file has.
    public let shape: Double?

    public init(framesPerSecond: Double?, range: VideoRange = .standard, width: Int? = nil, height: Int? = nil, shape: Double? = nil) {
        self.framesPerSecond = framesPerSecond
        self.range = range
        self.width = width
        self.height = height
        self.shape = shape
    }

    /// The shape the picture is shown in: as the engine says it, else
    /// as its size in the file has it. Nil where neither is known.
    public var shownShape: Double? {
        if let shape, shape > 0 { return shape }
        guard let width, let height, width > 0, height > 0 else { return nil }
        return Double(width) / Double(height)
    }
}
