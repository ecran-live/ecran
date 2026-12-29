import Domain
import Foundation
import Phrasebook

/// One of the connection's numbers, under its name: "Speed", "18.2 Mb/s".
public struct ConnectionFact: Equatable, Sendable, Identifiable {
    public let label: String
    public let value: String

    public init(_ label: String, _ value: String) {
        self.label = label
        self.value = value
    }

    public var id: String { label }
}

/// A play's connection in numbers, for whoever runs the server: kept
/// apart from the words the household reads, and
/// in the app's exact terms (the small print). Each line is there
/// only once it is known.
enum ConnectionFacts {
    static func list(of row: StreamRow, sample: EngineSample?, waitingOn: String?,
                     gateOpen: Bool, stalls: Int, stallSeconds: Double,
                     in words: any ConnectionPhrases = Phrasebook.english.connection) -> [ConnectionFact] {
        var facts = [ConnectionFact(words.version, [row.resolution?.lowercased(), row.release].compactMap { $0 }.joined(separator: " · "))]
        guard let sample else {
            if let waitingOn { facts.append(ConnectionFact(words.waitingOn, waitingOn)) }
            return facts
        }
        // At rest nothing is to arrive: "nothing arriving" would say that something is wrong.
        if !sample.complete, !sample.resting {
            facts.append(ConnectionFact(words.speed, sample.bytesPerSecond >= 6_250
                    ? String(format: "%.1f Mb/s", sample.bytesPerSecond * 8 / 1e6) : words.nothingArriving))
        }
        if let ms = sample.answeredInMs {
            facts.append(ConnectionFact(words.serverAnsweredIn, ms >= 1_000 ? String(format: "%.1f s", ms / 1_000) : String(format: "%.0f ms", ms)))
        }
        if let ahead = sample.ahead, !sample.complete {
            facts.append(ConnectionFact(words.ahead, !gateOpen
                    ? words.part(String(format: "%.0f", min(ahead, StartGate.seconds)), of: String(format: "%.0f s", StartGate.seconds))
                    : ahead >= 120 ? "\(Int(ahead / 60)) min" : "\(Int(ahead)) s"))
        }
        let local = megabytes(sample.localBytes)
        if sample.complete {
            facts.append(ConnectionFact(words.onThisDevice, words.theWholeFile(local)))
        } else if let size = sample.sizeBytes, size > 0 {
            facts.append(ConnectionFact(words.onThisDevice, words.part(local, of: megabytes(size))))
        }
        if sample.connections > 0 {
            facts.append(ConnectionFact(words.connections, sample.hangs == 0 ? "\(sample.connections)"
                    : words.connections(sample.connections, hung: sample.hangs)))
        }
        if let waitingOn { facts.append(ConnectionFact(words.waitingOn, waitingOn)) }
        if stalls > 0 {
            facts.append(ConnectionFact(words.stalls, String(format: "%d (%.1f s)", stalls, stallSeconds)))
        }
        return facts
    }

    /// "47 MB", "1.8 GB".
    private static func megabytes(_ bytes: Int64) -> String {
        let megabytes = Double(bytes) / 1e6
        return megabytes >= 1_000 ? String(format: "%.1f GB", megabytes / 1_000) : String(format: "%.0f MB", megabytes)
    }
}
