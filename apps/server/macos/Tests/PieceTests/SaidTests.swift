import Foundation
import Testing
@testable import Piece

/// The server's own lines, as the server's tests hold them to what it
/// writes (`apps/server/core/cmd/ecran-server/said_test.go`).
func said(_ name: String) throws -> Data {
    let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()    // PieceTests
        .deletingLastPathComponent()    // Tests
        .deletingLastPathComponent()    // apps/server/macos
        .deletingLastPathComponent()    // apps/server
        .appendingPathComponent("core/cmd/ecran-server/testdata/said/\(name)")
    // A checkout may end a line its own way: the server ends it with a line feed.
    return Data(String(decoding: try Data(contentsOf: file), as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n").utf8)
}

func read(_ bytes: Data) -> [Line] {
    var reading = Reading()
    return reading.take(bytes)
}

let theWord = "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"

@Test func aFirstStartsWordAndWhereItIsOpenedAreRead() throws {
    let lines = read(try said("first-start.txt"))
    #expect(lines.map(\.said).filter { $0 != .line } == [.word(theWord), .opensAt(URL(string: "http://localhost:32726/")!)])
}

@Test func theWordIsInNothingThatIsKept() throws {
    let lines = read(try said("first-start.txt"))
    #expect(lines.count == 9)
    for line in lines {
        #expect(!line.written.contains("ABCD"))
        #expect(!line.written.contains("6723"))
    }
    #expect(lines.filter { $0.written == Reading.wordWritten }.count == 1)
}

@Test func whateverStandsWhereTheWordIsExpectedIsNotKept() {
    // Not shaped as a word: not taken for one, and not written down either.
    for odd in ["    abcd-efgh-2345-6723-abcd-efgh-2345-6723", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723", "    ABCD EFGH 2345 6723 ABCD EFGH", "    short", "    " + String(repeating: "A", count: 5000)] {
        let lines = read(Data("x type this word:\n\n\(odd)\nafter\n".utf8))
        #expect(lines.map(\.said) == [.line, .line, .line, .line], "\(odd.prefix(50))")
        #expect(lines[2].written == Reading.wordWritten, "\(odd.prefix(50))")
        #expect(lines[3].written == "after")
    }
}

@Test func aWordIsReadOnlyAfterTheSentenceThatAsksForIt() {
    let lines = read(Data("    \(theWord)\n".utf8))
    #expect(lines.map(\.said) == [.line])
    // And one sentence gives one word.
    let twice = read(Data("type this word:\n    \(theWord)\n    \(theWord)\n".utf8))
    #expect(twice.map(\.said) == [.line, .word(theWord), .line])
}

@Test func thatItListensIsRead() throws {
    #expect(read(try said("listens.txt")).map(\.said) == [.listens])
    #expect(read(Data("2026/12/20 22:20:24 ecran-server 0.0.0 listens on 127.0.0.1:53211\n".utf8)).map(\.said) == [.listens])
    // A line of the log that only holds the words is not it.
    #expect(read(Data("2026/12/20 22:20:24 the collection's folder /films/ecran-server 1 listens on x is named\n".utf8)).map(\.said) == [.line])
    #expect(read(Data("ecran-server 0.1.0 listens on [::]:32726\n".utf8)).map(\.said) == [.line])
    #expect(read(Data("2026/12/20 22:20:24 ecran-server 0.1.0 listens on [::]:32726 and more\n".utf8)).map(\.said) == [.line])
    #expect(read(Data("2026/12/20 22:20:24 a/folder 1 listens on ecran-server\n".utf8)).map(\.said) == [.line])
    #expect(read(Data("2026/12/20 22:20:24 the server is not announced: it listens on 127.0.0.1:54410, which is no address of the home's network\n".utf8)).map(\.said) == [.line])
}

@Test func aNewerVersionIsRead() throws {
    #expect(read(try said("newer.txt")).map(\.said) == [.newer("0.2.0")])
    // A beta's version is one too, and a version that mends a fault of
    // security is said in a sentence of its own.
    #expect(read(try said("newer-beta.txt")).map(\.said) == [.newer("0.2.0-beta.3")])
    #expect(read(try said("security.txt")).map(\.said) == [.mends("0.2.1")])
    for no in [
        "2026/01/31 12:00:00 version 0.2.0-beta of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 version 0.2.0-beta. of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 version 0.2.0-rc.1 of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 version 0.2.0-beta.x of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 version 0.2-beta.1 of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 version 0.2.1 of the plugin is out, a security fix; this one is 0.2.0",
        "2026/01/31 12:00:00 version x of the server is out, a security fix; this one is 0.2.0",
        "version 0.2.1 of the server is out, a security fix; this one is 0.2.0",
        "2026/01/31 12:00:00 version 0.2 of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 version <b>x</b> of the server is out; this one is 0.1.0",
        "2026/01/31 12:00:00 the collection's folder version 0.2.0 of the server is out; this one is 0.1.0",
        "version 0.2.0 of the server is out; this one is 0.1.0",
    ] {
        #expect(read(Data((no + "\n").utf8)).map(\.said) == [.line], "\(no)")
    }
}

@Test func whyTheServerDidNotStartIsRead() throws {
    #expect(read(try said("refused.txt")).map(\.said) == [.refused("another server is using the records' folder")])
}

@Test func linesAreReadAsTheirBytesCome() throws {
    let whole = try said("first-start.txt") + (try said("listens.txt")) + (try said("newer.txt"))
    var reading = Reading()
    var lines: [Line] = []
    for byte in whole { lines += reading.take(Data([byte])) }
    #expect(lines.map(\.said).filter { $0 != .line } == [.word(theWord), .opensAt(Opening.here), .listens, .newer("0.2.0")])
    // A line that has not ended is not read yet.
    var open = Reading()
    #expect(open.take(Data("2026/01/31 12:00:00 ecran-server 0.1.0 listens on [::]:32726".utf8)).isEmpty)
    #expect(open.take(Data("\r\n".utf8)).map(\.said) == [.listens])
}

@Test func aLineIsReadToItsMostAndTheRestPassedOver() {
    let long = String(repeating: "a", count: Reading.lineMost + 1000)
    let lines = read(Data("\(long)\nnext\n".utf8))
    #expect(lines.count == 2)
    #expect(lines[0].written.utf8.count == Reading.lineMost)
    #expect(lines[1].written == "next")
    // A line that was cut is no sentence of the server's, whatever it begins with.
    let cut = read(Data(("ecran-server: " + long + "\n").utf8))
    #expect(cut.map(\.said) == [.line])
}

@Test func onlyThisMachinesOwnAddressIsOpened() {
    #expect(Opening.local("http://localhost:32726/") == URL(string: "http://localhost:32726/"))
    #expect(Opening.local("http://localhost:1/") != nil)
    for no in [
        "https://localhost:32726/", "http://localhost/", "http://localhost:32726", "http://localhost:32726/server",
        "http://localhost:32726/?word=x", "http://localhost:32726/#x", "http://user@localhost:32726/",
        "http://example.com:32726/", "http://localhost.example.com:32726/", "http://127.0.0.1:32726/",
        "http://localhost:0/", "http://localhost:99999/", "http://localhost:+80/", "http://localhost:-1/", "http://localhost: 80/", "http://LOCALHOST:32726/", "http://localhost:032726/",
        "file:///etc/hosts", "", " http://localhost:32726/", "http://localhost:32726/ x",
    ] {
        #expect(Opening.local(no) == nil, "\(no)")
    }
    let lines = read(Data("On this machine, open it at http://example.com:32726/\n".utf8))
    #expect(lines.map(\.said) == [.line])
}

@Test func theWordGoesIntoTheAddressAsThePageReadsIt() {
    let page = Opening.page(at: Opening.here, word: theWord)
    #expect(page.absoluteString == "http://localhost:32726/?word=\(theWord)")
    #expect(Opening.page(at: Opening.here, path: "/server").absoluteString == "http://localhost:32726/server")
}
