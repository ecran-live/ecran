import Domain
import Libmpv

extension MPVCore {
    /// What the loaded file's picture is: its rate from the file's
    /// header (`container-fps`), its range and size from the first
    /// picture decoded (`video-params`). Nil until a picture was
    /// decoded: before that mpv knows no range.
    func videoFormat() -> VideoFormat? {
        guard let transfer = text("video-params/gamma") else { return nil }
        let rate = number("container-fps").flatMap { $0 > 0 ? $0 : nil }
        return VideoFormat(framesPerSecond: rate, range: Self.range(transfer: transfer, dolbyVision: dolbyVisionProfile),
                           width: number("video-params/w").map(Int.init), height: number("video-params/h").map(Int.init),
                           shape: number("video-params/aspect"))
    }

    /// The Dolby Vision profile the file's picture track names, where
    /// it names one.
    private var dolbyVisionProfile: Int? {
        number("current-tracks/video/dolby-vision-profile").flatMap { $0 > 0 ? Int($0) : nil }
    }

    /// mpv's name for the picture's transfer curve says the range: `pq`
    /// is HDR10's (and Dolby Vision's, which the track then says), `hlg`
    /// the broadcasters'; every other one is the standard range.
    private static func range(transfer: String, dolbyVision: Int?) -> VideoRange {
        if dolbyVision != nil { return .dolbyVision }
        switch transfer {
        case "pq": return .hdr10
        case "hlg": return .hlg
        default: return .standard
        }
    }
}
