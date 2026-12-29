import Domain
import Foundation
import Testing

@Suite struct AppLinkTests {
    @Test func aLinkIsWrittenAsAnAddressAndReadBack() {
        let links: [(AppLink, String)] = [
            (.play(.episode(seriesID: "tt2359704", season: 6, number: 5)), "ecran://play/series/tt2359704:6:5"),
            (.play(.film(titleID: "tt0083658")), "ecran://play/movie/tt0083658"),
            (.title(id: "tt2359704", isSeries: true), "ecran://title/series/tt2359704"),
            (.title(id: "tt0083658", isSeries: false), "ecran://title/movie/tt0083658"),
            // A special is season 0.
            (.play(.episode(seriesID: "tt0108778", season: 0, number: 3)), "ecran://play/series/tt0108778:0:3"),
        ]
        for (link, address) in links {
            #expect(link.url?.absoluteString == address)
            #expect(URL(string: address).flatMap(AppLink.init(url:)) == link)
        }
    }

    @Test func thePageOfWhatIsPlayedIsItsTitles() {
        #expect(AppLink.title(of: .episode(seriesID: "tt2359704", season: 6, number: 5)) == .title(id: "tt2359704", isSeries: true))
        #expect(AppLink.title(of: .film(titleID: "tt0083658")) == .title(id: "tt0083658", isSeries: false))
    }

    @Test func anythingElseIsNotALink() {
        let refused = [
            "https://play/movie/tt0083658",                 // another scheme
            "ecran://play/movie/blade-runner",       // not an id the server serves
            "ecran://play/movie/tt0083658:1:2",      // a film has no episode
            "ecran://play/series/tt2359704",         // which episode
            "ecran://play/series/tt2359704:6",
            "ecran://play/series/tt2359704:6:0",
            "ecran://play/series/tt2359704:six:5",
            "ecran://title/series/tt2359704:6:5",
            "ecran://title/show/tt2359704",
            "ecran://delete/movie/tt0083658",
            "ecran://play/movie/tt0083658/extra",
            "ecran://play",
        ]
        for address in refused {
            #expect(URL(string: address).flatMap(AppLink.init(url:)) == nil, "\(address)")
        }
    }
}
