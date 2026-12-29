import Foundation
import Networking

/// A certificate a server made for itself, as one at home does: a key on
/// P-256 that is made for the test and signs for itself, under a name that is
/// nobody's. Made by the system's own `openssl`.
public final class ShownCertificate: Sendable {
    /// The certificate and its key, for a server to show.
    public let file: URL
    /// The public key, as a pairing hands it over.
    public let key: [UInt8]

    public var held: HeldKey { HeldKey(key)! }

    /// `days`: negative for one whose days are over.
    public init(days: Int = 3650) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("shown-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = directory.appendingPathComponent("shown.pem")
        let made = directory.appendingPathComponent("made.pem").path, shown = directory.appendingPathComponent("certificate.pem").path
        _ = try Self.openssl("ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", made)
        _ = try Self.openssl("req", "-x509", "-new", "-key", made, "-subj", "/CN=Ecran", "-days", String(days), "-out", shown)
        key = Array(try Self.openssl("ec", "-in", made, "-pubout", "-outform", "DER"))
        try (Data(contentsOf: URL(fileURLWithPath: shown)) + Data(contentsOf: URL(fileURLWithPath: made))).write(to: file)
    }

    deinit { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

    private static func openssl(_ arguments: String...) throws -> Data {
        let process = Process(), out = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
        process.arguments = arguments
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        try process.run()
        let said = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.executableRuntimeMismatch) }
        return said
    }
}
