import Domain
import Foundation

/// What a file's picture is, in the log's words: "1920 × 804, 23.976 a
/// second, standard range".
enum VideoWords {
    static func of(_ video: VideoFormat) -> String {
        var parts: [String] = []
        if let width = video.width, let height = video.height { parts.append("\(width) × \(height)") }
        parts.append(video.framesPerSecond.map { "\(rate($0)) a second" } ?? "no rate in the file's header")
        parts.append(range(video.range))
        return parts.joined(separator: ", ")
    }

    /// A rate as it is spoken of: "25", "23.976", "59.94".
    static func rate(_ framesPerSecond: Double) -> String {
        let text = String(format: "%.3f", framesPerSecond)
        guard text.contains(".") else { return text }
        var trimmed = Substring(text)
        while trimmed.hasSuffix("0") { trimmed = trimmed.dropLast() }
        return String(trimmed.hasSuffix(".") ? trimmed.dropLast() : trimmed)
    }

    static func range(_ range: VideoRange) -> String {
        switch range {
        case .standard: return "standard range"
        case .hdr10: return "HDR10"
        case .hlg: return "HLG"
        case .dolbyVision: return "Dolby Vision"
        }
    }
}
