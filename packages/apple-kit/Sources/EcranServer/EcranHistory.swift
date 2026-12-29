import Domain
import Foundation

// The history of a profile's plays, as the contract writes it: its
// `history` and `history-line`.

/// `history-line`: one play. No moment of a clock is on the wire: a server
/// says how long ago the play began, and this device reads it into its
/// own clock.
struct HistoryLineWire: Decodable, Equatable {
    struct DeviceWire: Decodable, Equatable {
        let name: String
        let platform: String?
    }

    let id: String
    let title: PlaceWire.Title
    let state: String
    let position: Double?
    let duration: Double?
    let ago: Int
    let device: DeviceWire?
    let here: Bool?

    /// Nil for a line that is not as the contract says.
    func line(now: Date) -> HistoryLine? {
        // "here" is said where it is so, and not at all otherwise.
        guard EcranHistory.isALineID(id), let playable = title.playable, ago >= 0, here != false else { return nil }
        if let device, !EcranHistory.isADevice(name: device.name, platform: device.platform) { return nil }
        let reach: HistoryLine.Reach
        switch (state, position, duration) {
        case ("left", let position?, let duration?) where position > 0 && position <= duration && duration <= PlaceWire.longest:
            reach = .left(position: position, duration: duration)
        case ("watched", nil, nil):
            reach = .watched(duration: nil)
        case ("watched", nil, let duration?) where duration > 0 && duration <= PlaceWire.longest:
            reach = .watched(duration: duration)
        default:
            return nil
        }
        return HistoryLine(id: id, playable: playable, reach: reach, began: now.addingTimeInterval(-Double(ago)),
                           device: device.map { HistoryLine.Device(name: $0.name, platform: $0.platform) }, here: here == true)
    }
}

/// `history`.
struct HistoryAnswer: Decodable {
    static let most = 50

    let lines: [HistoryLineWire]
    let more: String?
}

/// The history of a profile's plays on an Ecran server: `GET` and `DELETE
/// /v1/profiles/{profile}/history`, and `DELETE …/history/{line}`.
struct EcranHistory: HistoryKeeping {
    let ask: ServerAsk
    var now: @Sendable () -> Date = { Date() }
    /// The server answers these from its own files.
    var timeout: TimeInterval = 15

    func page(before mark: String?, of profile: String) async throws -> HistoryPage {
        do {
            guard Profile.isAnID(profile) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            // A mark is said back as it came; what is none is not said.
            let before = mark.flatMap { EcranStandings.isAMark($0) ? "?before=\($0)" : nil } ?? ""
            let answer: HistoryAnswer = try await ask.send("GET", "/v1/profiles/\(profile)/history\(before)", timeout: timeout)
            let moment = now()
            guard answer.lines.count <= HistoryAnswer.most, answer.more.map(EcranStandings.isAMark) ?? true else { throw Unreadable() }
            let lines = try answer.lines.map { wire in
                guard let line = wire.line(now: moment) else { throw Unreadable() }
                return line
            }
            return HistoryPage(lines: lines, more: answer.more)
        } catch is Unreadable {
            throw Failure.server(ServerAsk.Refusal(status: 200, word: nil))
        } catch {
            throw Self.refusal(error)
        }
    }

    func forget(line id: String, of profile: String) async throws {
        do {
            // What is no id of the contract's is in no address.
            guard Profile.isAnID(profile), Self.isALineID(id) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            try await ask.tell("DELETE", "/v1/profiles/\(profile)/history/\(id)", nil, timeout: timeout)
        } catch {
            throw Self.refusal(error)
        }
    }

    func forgetAll(of profile: String) async throws {
        do {
            guard Profile.isAnID(profile) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            try await ask.tell("DELETE", "/v1/profiles/\(profile)/history", nil, timeout: timeout)
        } catch {
            throw Self.refusal(error)
        }
    }

    /// An answer that is none of the contract's.
    private struct Unreadable: Error {}

    private static func refusal(_ error: any Error) -> any Error {
        switch error {
        case let refusal as ServerAsk.Refusal where refusal.status == 429 && refusal.word == "busy":
            return StandingRefusal.busy
        case let refusal as ServerAsk.Refusal where refusal.status == 404 && refusal.word == "not-found":
            return StandingRefusal.noSuchProfile
        default:
            return Failure.server(error)
        }
    }

    /// Whether a word is one a server knows a line by: 16 small hex
    /// digits.
    static func isALineID(_ id: String) -> Bool {
        id.utf8.count == 16 && id.utf8.allSatisfy { (0x30...0x39).contains($0) || (0x61...0x66).contains($0) }
    }

    /// Whether what a line says of its device is as the contract says: a
    /// name of 1 to 64 characters, and for what it runs 2 to 16 small
    /// letters or nothing.
    static func isADevice(name: String, platform: String?) -> Bool {
        guard (1...64).contains(name.count) else { return false }
        return platform.map { (2...16).contains($0.utf8.count) && $0.utf8.allSatisfy { (0x61...0x7A).contains($0) } } ?? true
    }
}
