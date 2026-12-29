import Domain
import Foundation
import Testing

@Suite struct StreamRowTests {
    @Test(arguments: [
        (StreamRow.Delivery.ownFile, true),
        (.elsewhere, true),
        (.other, true),
        (.hls, false),
        (.none, false),
    ])
    func theAppOffersWhatItCanFetchAsAFile(delivery: StreamRow.Delivery, offered: Bool) {
        #expect(StreamRow(id: 0, delivery: delivery, source: "s", release: "r").isOffered == offered)
    }

    private let episode = Playable.episode(seriesID: "tt0108778", season: 10, number: 2)

    private func row(_ address: String, id: Int = 0, delivery: StreamRow.Delivery = .ownFile, release: String = "Friends.S10.1080p",
                     file: String? = "Friends.S10E02.mkv", bytes: Int64? = 1_800_000_000, sourceCount: Int? = 113) -> StreamRow {
        StreamRow(id: id, delivery: delivery, source: "Home", release: release, url: URL(string: address),
                  fileName: file, fileBytes: bytes, sourceCount: sourceCount)
    }

    @Test func aFileIsTheSameFileUnderAnotherAddressAndAnotherPlaceInTheList() {
        // The server puts a new tag into the address in every list, and
        // the order and the peers move.
        let then = FileKey(playable: episode, row: row("https://server.test/t/file/a?s=ab12"))
        let now = FileKey(playable: episode, row: row("https://server.test/t/file/a?s=zz99", id: 3, sourceCount: 97))
        #expect(then == now)
        let request = PlaybackRequest(playable: episode, row: row("https://server.test/t/file/a?s=q"), heading: "Friends · S10 · E2")
        #expect(request.fileKey == then)
    }

    @Test func anotherEpisodeReleaseDeliveryOrFileIsAnotherFile() {
        let key = FileKey(playable: episode, row: row("https://server.test/t/file/a"))
        let other = Playable.episode(seriesID: "tt0108778", season: 10, number: 3)
        #expect(FileKey(playable: other, row: row("https://server.test/t/file/a")) != key)
        #expect(FileKey(playable: episode, row: row("https://server.test/t/file/a", release: "Friends.S10.720p")) != key)
        #expect(FileKey(playable: episode, row: row("https://server.test/t/elsewhere/a", delivery: .elsewhere)) != key)
        #expect(FileKey(playable: episode, row: row("https://server.test/t/file/a", file: "Friends.S10E02.PROPER.mkv")) != key)
        #expect(FileKey(playable: episode, row: row("https://server.test/t/file/a", bytes: 1_800_000_001)) != key)
    }
}
