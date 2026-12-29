import Foundation

/// What the server wrote since it was last started, kept in a file for its
/// owner to read: the app has no window for it. A first start's word is not
/// in it (`Line.written` never holds one), and it does not grow without end.
public final class Written {
    /// The file holds this many bytes of a start at the most.
    public static let most = 1 << 20
    static let full = "(the server wrote more than is kept here)\n"

    private let file: URL
    private var handle: FileHandle?
    private var kept = 0
    private var saidFull = false

    public init(at file: URL) {
        self.file = file
    }

    /// Begins the file anew, for its owner alone.
    public func begin() {
        try? handle?.close()
        kept = 0
        saidFull = false
        FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
        handle = try? FileHandle(forWritingTo: file)
    }

    public func keep(_ line: Line) {
        keep(line.written)
    }

    /// A line of the app's own, among the server's.
    public func keep(_ text: String) {
        guard let handle else { return }
        let bytes = Data((text + "\n").utf8)
        if kept + bytes.count > Self.most {
            if !saidFull {
                saidFull = true
                try? handle.write(contentsOf: Data(Self.full.utf8))
            }
            return
        }
        kept += bytes.count
        try? handle.write(contentsOf: bytes)
    }
}
