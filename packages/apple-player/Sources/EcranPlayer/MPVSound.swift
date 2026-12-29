import Domain
import Libmpv

extension MPVCore {
    /// How loud mpv plays, of what the device plays: its own level, in
    /// hundredths, and its own silence, which keeps the level.
    func play(at sound: Sound) {
        set("volume", to: String(sound.percent))
        set("mute", to: sound.isMuted)
    }
}
