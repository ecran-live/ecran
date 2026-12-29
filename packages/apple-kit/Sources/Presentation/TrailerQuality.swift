/// The name a picture's size goes by: "1080p", "720p".
///
/// A wide film's picture is cut at its top and bottom, not made
/// smaller: 1920 by 800 is 1080p's picture, and is called that. A size
/// between two names goes by the lower one.
public enum TrailerQuality {
    static let names = [2160, 1440, 1080, 720, 480, 360, 240]

    /// Nil for a picture with no size (a file that has none).
    public static func name(width: Int, height: Int) -> String? {
        guard width > 0, height > 0 else { return nil }
        let lines = max(height, Int((Double(width) * 9 / 16).rounded()))
        // An encoder may leave a few lines off: 1920 by 1072 is 1080p.
        let named = names.first { Double(lines) >= Double($0) * 0.97 }
        return "\(named ?? lines)p"
    }
}
