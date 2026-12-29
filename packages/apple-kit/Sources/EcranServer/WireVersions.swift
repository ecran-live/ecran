import Domain
import Foundation

// What there is to play: the question, the answer, and how one version of
// it becomes a row of the app's.

/// `versions-ask`: the title goes in the body, never in an address.
struct VersionsAsk: Encodable, Equatable {
    struct Title: Encodable, Equatable {
        struct IDs: Encodable, Equatable { let imdb: String }
        let kind: String
        let ids: IDs
        let season: Int?
        let episode: Int?
    }
    let title: Title

    /// Nil for what the contract has no question for: another id than
    /// IMDb's, a season or an episode outside its bounds.
    init?(_ playable: Playable) {
        let id = playable.titleID
        guard id.isAnIMDbID else { return nil }
        switch playable {
        case .film:
            title = Title(kind: "movie", ids: .init(imdb: id), season: nil, episode: nil)
        case .episode(_, let season, let number):
            guard (0...9999).contains(season), (1...99999).contains(number) else { return nil }
            title = Title(kind: "series", ids: .init(imdb: id), season: season, episode: number)
        }
    }
}

/// `versions`.
struct VersionsAnswer: Decodable {
    let versions: [Version]
    /// A plugin that was asked did not answer.
    let partial: Bool
}

struct Version: Decodable {
    struct File: Decodable {
        let name: String?
        let bytes: Int64?
    }

    struct Video: Decodable {
        enum Range: String, Decodable { case hdr10, hdr10Plus = "hdr10-plus", dolbyVision = "dolby-vision", hlg }
        let height: Int?
        let hdr: Range?
    }

    let play: String
    let label: String
    let source: String?
    let file: File?
    let video: Video?
    let audio: [String]
    let dubbed: Bool
    let holders: Int?

    enum CodingKeys: CodingKey { case play, label, source, file, video, audio, dubbed, holders }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        play = try container.decode(String.self, forKey: .play)
        label = try container.decode(String.self, forKey: .label)
        source = try container.decodeIfPresent(String.self, forKey: .source)
        file = try container.decodeIfPresent(File.self, forKey: .file)
        video = try container.decodeIfPresent(Video.self, forKey: .video)
        audio = try container.decodeIfPresent([String].self, forKey: .audio) ?? []
        dubbed = try container.decode(Bool.self, forKey: .dubbed)
        holders = try container.decodeIfPresent(Int.self, forKey: .holders)

        let holds = (54...2048).contains(play.utf8.count) && play.isInTheWiresAlphabet
            && label.isALine(of: 200)
            && source?.isALine(of: 24) ?? true
            && file?.name?.isALine(of: 255) ?? true
            && file?.bytes.map { (1...1_125_899_906_842_624).contains($0) } ?? true
            && video?.height.map { (1...10_000).contains($0) } ?? true
            && audio.count <= 16 && audio.allSatisfy(Self.isALanguage)
            && holders.map { (0...1_000_000_000).contains($0) } ?? true
        guard holds else {
            throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: "a version that is not as the contract says"))
        }
    }

    /// `en`, `pt-BR`, `es-419`.
    private static func isALanguage(_ tag: String) -> Bool {
        let parts = tag.split(separator: "-", omittingEmptySubsequences: false).map { Array($0.utf8) }
        guard let language = parts.first, (2...3).contains(language.count), language.allSatisfy({ (0x61...0x7a).contains($0) }) else { return false }
        guard parts.count > 1 else { return true }
        let region = parts[1]
        return parts.count == 2 && (region.count == 2 && region.allSatisfy { (0x41...0x5a).contains($0) }
            || region.count == 3 && region.allSatisfy { (0x30...0x39).contains($0) })
    }

    /// The version as the app's row. It plays from an address that holds its
    /// reference and no credential.
    func row(at place: Int, on address: ServerAddress, heldTo key: [UInt8]?) -> StreamRow {
        StreamRow(id: place, delivery: .ownFile, source: source ?? "", resolution: video?.height.map { "\($0)p" }, release: label,
                  facts: [video?.hdr?.rawValue, audio.isEmpty ? nil : audio.joined(separator: " ")].compactMap { $0 },
                  url: address.url("/v1/play/\(play)"), heldTo: key, fileName: file?.name, fileBytes: file?.bytes,
                  sourceCount: holders, dubbed: dubbed)
    }
}
