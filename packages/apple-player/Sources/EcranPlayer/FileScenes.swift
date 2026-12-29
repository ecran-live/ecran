import Domain
import Foundation
@preconcurrency import Playback

/// The pictures over the bar's knob for one play: the
/// engine's answer to "what is the picture at this place", from this
/// Apple TV's own copy of the file.
///
/// It keeps a `SceneReader` open on the play's `ByteStore`, on a queue
/// of its own beside the player. The log gets the first picture, with
/// how long it took and what the file is, and the first place that
/// could not be read, with why; how many pictures a hold had and how
/// long the knob waited for them is the screen model's to say.
///
/// A place that is not here by the file's index costs nothing and
/// leaves the reader open. Any other look that fails closes it, and
/// the next opens one anew. A
/// file that cannot be read this way at all (five looks in a row that
/// failed for another reason than a part not being here) is left
/// alone for the rest of the play, and the log says why.
final class FileScenes: @unchecked Sendable {
    /// How wide the pictures are made: drawn 400 points wide, which is
    /// 800 pixels of a 4K set.
    static let width = 640
    private static let givesUpAfter = 5

    private let store: ByteStore
    private let note: @Sendable (String) -> Void
    private let queue = DispatchQueue(label: "file-scenes", qos: .userInitiated)
    // All below on `queue`.
    private var reader: SceneReader?
    private var closed = false
    private var gaveUp = false
    private var unreadableInARow = 0
    private var saidFirst = false
    private var saidUnreadable = false

    init(store: ByteStore, note: @escaping @Sendable (String) -> Void) {
        self.store = store
        self.note = note
    }

    func picture(near seconds: Double) async -> ScenePicture? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in continuation.resume(returning: take(seconds)) }
        }
    }

    /// The play is over: the reader lets go of the file. It waits for
    /// a look that is under way (a few milliseconds; a third of a
    /// second at the very most), so that nothing reads the file after.
    func close() {
        queue.sync {
            closed = true
            reader = nil
        }
    }

    private func take(_ seconds: Double) -> ScenePicture? {
        guard !closed, !gaveUp else { return nil }
        let began = DispatchTime.now().uptimeNanoseconds
        let open: SceneReader
        if let reader {
            open = reader
        } else {
            switch SceneReader.open(store) {
            case .success(let opened): open = opened
            case .failure(let why):
                failed(why)
                return nil
            }
            reader = open
        }
        switch open.picture(near: seconds, width: Self.width) {
        case .success(let picture):
            unreadableInARow = 0
            if !saidFirst {
                saidFirst = true
                note(String(format: "scenes: the first picture over the knob read in %.0f ms, a keyframe of this Apple TV's copy of the file (%@), made %d × %d",
                            Double(DispatchTime.now().uptimeNanoseconds - began) / 1e6, open.words, picture.width, picture.height))
            }
            return picture
        case .failure(.notHere):
            return nil
        case .failure(let why):
            reader = nil
            failed(why)
            return nil
        }
    }

    private func failed(_ why: SceneReader.Failure) {
        switch why {
        case .notHere, .gap:
            // Not the file's fault, and the model counts these.
            break
        case .unreadable(let words):
            unreadableInARow += 1
            if !saidUnreadable {
                saidUnreadable = true
                note("scenes: a place had no picture over the knob: \(words)")
            }
            if unreadableInARow == Self.givesUpAfter {
                gaveUp = true
                note("scenes: no more pictures over the knob for this file: \(words)")
            }
        }
    }
}
