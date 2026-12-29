import Foundation
import TestSupport

/// `Tests/Tools/badlink.py`, run on a free port over a temporary
/// directory: the imitation bad link the downloader was measured against.
final class Badlink {
    static let script = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tools/badlink.py")

    /// Skipped with `ECRAN_SKIP_BADLINK=1`, and where the script or
    /// python3 is missing.
    static let available: Bool = {
        guard ProcessInfo.processInfo.environment["ECRAN_SKIP_BADLINK"] == nil,
              FileManager.default.fileExists(atPath: script.path) else { return false }
        let which = Process()
        which.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        which.arguments = ["python3", "--version"]
        which.standardOutput = FileHandle.nullDevice
        which.standardError = FileHandle.nullDevice
        return (try? which.run()) != nil && { which.waitUntilExit(); return which.terminationStatus == 0 }()
    }()

    let directory: URL
    let port: Int
    /// Where it answers encrypted; nil where it was given nothing to show.
    let encryptedPort: Int?
    private let process = Process()

    /// `files`: name (may hold a folder) → content. `shows`: what it shows
    /// encrypted; `other`: what it shows there while `another` is on.
    init(mbps: Double, files: [String: Data], shows: ShownCertificate? = nil, other: ShownCertificate? = nil) async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("badlink-\(UUID().uuidString)", isDirectory: true)
        for (name, data) in files {
            let url = directory.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url)
        }
        port = try Self.freePort()
        encryptedPort = shows == nil ? nil : try Self.freePort()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", Self.script.path, directory.path, "--port", String(port), "--mbps", String(mbps)]
        if let shows, let encryptedPort { process.arguments! += ["--tls", String(encryptedPort), "--shows", shows.file.path] }
        if let other { process.arguments! += ["--other", other.file.path] }
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        for _ in 0..<100 {
            if (try? await control("status")) != nil { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        stop()
        throw CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: "badlink did not come up on port \(port)"])
    }

    deinit { stop() }

    func url(_ name: String) -> URL {
        URL(string: "http://127.0.0.1:\(port)/\(name)")!
    }

    func encrypted(_ name: String) -> URL {
        URL(string: "https://127.0.0.1:\(encryptedPort ?? 0)/\(name)")!
    }

    /// One of badlink's one-shot faults: `hang?secs=20`. Returns the
    /// moment it was asked for.
    @discardableResult
    func inject(_ action: String) async throws -> Date {
        let at = Date()
        try await control(action)
        return at
    }

    func stop() {
        if process.isRunning { process.terminate() }
        try? FileManager.default.removeItem(at: directory)
    }

    @discardableResult
    private func control(_ action: String) async throws -> Data {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/_badlink/\(action)")!)
        request.timeoutInterval = 2
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: "badlink refused \(action)"])
        }
        return data
    }

    private static func freePort() throws -> Int {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        defer { close(fd) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        address.sin_port = 0
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, length) == 0 && getsockname(fd, $0, &length) == 0 }
        }
        guard fd >= 0, bound else { throw POSIXError(.EADDRNOTAVAIL) }
        return Int(UInt16(bigEndian: address.sin_port))
    }
}

/// Bytes that differ everywhere, so a misplaced piece cannot go unseen.
func testBytes(_ count: Int, seed: UInt64 = 1) -> Data {
    var state = seed &* 0x9E37_79B9_7F4A_7C15 | 1
    var data = Data(count: count)
    data.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) in
        var i = 0
        while i < count {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            var word = state
            let n = min(8, count - i)
            withUnsafeBytes(of: &word) { raw.baseAddress!.advanced(by: i).copyMemory(from: $0.baseAddress!, byteCount: n) }
            i += n
        }
    }
    return data
}
