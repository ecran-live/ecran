import CryptoKit
import Domain
import Foundation

/// `profiles`: who watches on the devices of this home, or of this guest.
struct ProfilesAnswer: Decodable {
    /// `profile`: one of them, as a device is shown it and as it says it.
    struct One: Codable {
        let id: String
        let name: String
        let colour: Int
        let picture: String?

        enum CodingKeys: CodingKey { case id, name, colour, picture }

        init(_ profile: Profile) {
            id = profile.id
            name = profile.name
            colour = profile.colour
            picture = profile.picture
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            name = try container.decode(String.self, forKey: .name)
            colour = try container.decode(Int.self, forKey: .colour)
            picture = try container.decodeIfPresent(String.self, forKey: .picture)
            guard Profile.isAnID(id), name.isALine(of: Profile.longestNameToAServer), name == name.trimmingCharacters(in: .whitespacesAndNewlines),
                  (0..<EcranProfiles.colours).contains(colour), picture.map(Profile.isAPicture) ?? true else {
                throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "a profile that is not as the contract says"))
            }
        }

        var profile: Profile { Profile(id: id, name: name, colour: colour, picture: picture) }
    }

    let profiles: [One]

    enum CodingKeys: CodingKey { case profiles }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profiles = try container.decode([One].self, forKey: .profiles)
        guard profiles.count <= EcranProfiles.most, Set(profiles.map(\.id)).count == profiles.count else {
            throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "profiles that are not as the contract says"))
        }
    }
}

/// The profiles an Ecran server keeps for the home, or the guest, this
/// device is of: `GET /v1/profiles`, and `PUT` and `DELETE
/// /v1/profiles/{profile}`.
struct EcranProfiles: ProfileKeeping {
    /// How many a home, or a guest, has, and how many colours a picture.
    static let most = 6
    static let colours = 6

    let ask: ServerAsk
    let server: String
    /// The server answers these from its own records.
    var timeout: TimeInterval = 15

    func profiles() async throws -> [Profile] {
        do {
            let answer: ProfilesAnswer = try await ask.send("GET", "/v1/profiles", timeout: timeout)
            return answer.profiles.map(\.profile)
        } catch {
            throw Failure.server(error)
        }
    }

    func keep(_ profile: Profile) async throws {
        do {
            // What is no id of the contract's is in no address.
            guard Profile.isAnID(profile.id) else { throw ServerAsk.Refusal(status: 400, word: "refused") }
            try await ask.tell("PUT", "/v1/profiles/\(profile.id)", ProfilesAnswer.One(profile), timeout: timeout)
        } catch let refusal as ServerAsk.Refusal where refusal.status == 409 && refusal.word == "taken" {
            throw ProfileRefusal.taken
        } catch let refusal as ServerAsk.Refusal where refusal.status == 409 && refusal.word == "full" {
            throw ProfileRefusal.full
        } catch {
            throw Failure.server(error)
        }
    }

    func remove(_ id: String) async throws {
        do {
            guard Profile.isAnID(id) else { return }
            try await ask.tell("DELETE", "/v1/profiles/\(id)", nil, timeout: timeout)
        } catch {
            throw Failure.server(error)
        }
    }

    func ofAGuest() async throws -> Bool {
        do {
            let answer: DeviceAnswer = try await ask.send("GET", "/v1/device", timeout: timeout)
            return answer.guest ?? false
        } catch {
            throw Failure.server(error)
        }
    }

    /// `device`: who this device is to the server. Only whose it is, is
    /// read here.
    private struct DeviceAnswer: Decodable {
        let name: String
        let guest: Bool?
    }

    /// What tells one server from another: of its key, which every device
    /// paired with it holds, and nothing that opens it.
    static func name(ofKey key: [UInt8]) -> String {
        SHA256.hash(data: Data(key)).prefix(12).map { String(format: "%02x", $0) }.joined()
    }
}
