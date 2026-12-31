import Foundation
import Testing
@testable import Piece

func titles(_ standing: Standing) -> [String] {
    Face(standing).items.map { $0?.title ?? "-" }
}

func does(_ standing: Standing) -> [Face.Does] {
    Face(standing).items.compactMap { $0?.does }
}

@Test func theMenuSaysHowTheServerStands() {
    var standing = Standing()
    #expect(titles(standing).first == "The server is stopped")
    #expect(does(standing) == [.start, .atSignIn, .showWritten, .quit])

    standing.started()
    #expect(titles(standing).first == "The server is starting")
    #expect(does(standing) == [.stop, .atSignIn, .showWritten, .quit])

    standing.heard(.listens)
    #expect(titles(standing).first == "The server is running")
    #expect(does(standing) == [.openPage, .stop, .atSignIn, .showWritten, .quit])

    standing.over(stopped: true)
    #expect(titles(standing).first == "The server is stopped")
    #expect(does(standing) == [.start, .atSignIn, .showWritten, .quit])
}

@Test func aServerThatDidNotStartSaysWhy() {
    var standing = Standing()
    standing.started()
    standing.heard(.refused("another server is using the records' folder"))
    #expect(titles(standing).first == "The server is starting")
    standing.over(stopped: false)
    #expect(Array(titles(standing).prefix(2)) == ["The server is not running", "another server is using the records' folder"])
    #expect(does(standing).first == .start)

    // Started again, it says nothing of the last time.
    standing.started()
    standing.over(stopped: false)
    #expect(Array(titles(standing).prefix(2)) == ["The server is not running", "-"])

    var long = Standing()
    long.started()
    long.heard(.refused(String(repeating: "w", count: 300)))
    long.over(stopped: false)
    #expect(titles(long)[1].count == 80)
}

@Test func aNewerVersionIsSaidAndOpensThePageOnlyWhileTheServerRuns() {
    var standing = Standing()
    standing.started()
    standing.heard(.listens)
    #expect(!titles(standing).contains { $0.contains("is out") })
    standing.heard(.newer("0.2.0"))
    #expect(titles(standing)[1] == "Version 0.2.0 is out")
    #expect(does(standing).first == .openVersion)
    standing.over(stopped: true)
    #expect(titles(standing)[1] == "Version 0.2.0 is out")
    #expect(!does(standing).contains(.openVersion))
    // A server started again says it anew, or not.
    standing.started()
    #expect(!titles(standing).contains { $0.contains("is out") })
    // One that mends a fault of security says so, until the server says
    // otherwise.
    standing.heard(.listens)
    standing.heard(.mends("0.2.1"))
    #expect(titles(standing)[1] == "Version 0.2.1 is out, a security fix")
    #expect(does(standing).first == .openVersion)
    standing.heard(.newer("0.3.0-beta.1"))
    #expect(titles(standing)[1] == "Version 0.3.0-beta.1 is out")
    standing.heard(.mends("0.2.1"))
    standing.started()
    standing.heard(.newer("0.2.1"))
    #expect(titles(standing)[1] == "Version 0.2.1 is out")
}

@Test func aWordAndAnAddressChangeNothingOfTheMenu() {
    var standing = Standing()
    standing.started()
    let before = Face(standing)
    standing.heard(.word("ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"))
    standing.heard(.opensAt(Opening.here))
    standing.heard(.line)
    #expect(Face(standing) == before)
    for item in Face(standing).items { #expect(item?.title.contains("ABCD") != true) }
}

@Test func openingAtSignInIsShownAsItIs() {
    var standing = Standing()
    #expect(Face(standing).items.compactMap { $0 }.first { $0.does == .atSignIn }?.checked == false)
    standing.atSignIn = true
    #expect(Face(standing).items.compactMap { $0 }.first { $0.does == .atSignIn }?.checked == true)
}
