import Domain
import Testing

/// Where a pairing's code is typed: at a name with a certificate the
/// server's page, from everywhere; at an address of the home's the ways
/// that are open, and no address a browser on another machine is refused at.
@Suite struct CodePlaceTests {
    /// A machine that has the addresses it is given, and counts its asks.
    private struct Machine: OwnAddresses {
        var has: Set<String> = []
        func holds(_ numbers: String) -> Bool { has.contains(numbers) }
    }

    private func address(_ typed: String) throws -> ServerAddress { try ServerAddress(typed: typed) }

    @Test(arguments: ["https://server.example.com", "https://server.example.com:8443", "https://192.0.2.10"])
    func atANameThePageIsTheServersOwnFromEverywhere(typed: String) throws {
        let server = try address(typed)
        for own in [nil, Machine(has: ["192.0.2.10"])] as [Machine?] {
            let place = CodePlace(of: server, own: own)
            #expect(place.opens == server.text && place.onItsMachine == nil)
            #expect(place.opensHere?.absoluteString == server.text + "/devices/pair")
            #expect(place.picture == place.opensHere)
        }
    }

    /// The safeguard: nothing on the page leads a browser to the address a
    /// server refuses its pages at.
    @Test(arguments: ["10.0.0.2", "10.0.0.2:8080", "server.local", "server", "[fd00::1]"])
    func atHomeNoBrowserIsLedToTheHomesAddress(typed: String) throws {
        let server = try address(typed)
        for own in [nil, Machine()] as [Machine?] {
            let place = CodePlace(of: server, own: own)
            #expect(place.opens == nil && place.picture == nil && place.opensHere == nil)
        }
        let here = CodePlace(of: server, own: Machine(has: ["10.0.0.2", "fd00::1"]))
        #expect(here.opens == nil && here.picture == nil)
        #expect(here.opensHere.map { $0.host == "localhost" } ?? true)
    }

    @Test(arguments: [("10.0.0.2", "http://localhost:32726"), ("10.0.0.2:8080", "http://localhost:8080"), ("server.local", "http://localhost:32726"),
                      ("[fd00::1]:9000", "http://localhost:9000")])
    func atHomeTheServersOwnMachineIsSaidWithThePortItAnswersAt(typed: String, said: String) throws {
        #expect(CodePlace(of: try address(typed)).onItsMachine == said)
    }

    @Test func aBrowserHereIsHandedLocalhostOnlyOnTheServersOwnMachine() throws {
        let mine = Machine(has: ["10.0.0.2", "fd00::1"])
        #expect(CodePlace(of: try address("10.0.0.2"), own: mine).opensHere?.absoluteString == "http://localhost:32726/devices/pair")
        #expect(CodePlace(of: try address("10.0.0.2:8080"), own: mine).opensHere?.absoluteString == "http://localhost:8080/devices/pair")
        #expect(CodePlace(of: try address("[fd00::1]"), own: mine).opensHere?.absoluteString == "http://localhost:32726/devices/pair")
        // Another machine's address, and a name, which is not looked up.
        #expect(CodePlace(of: try address("10.0.0.3"), own: mine).opensHere == nil)
        #expect(CodePlace(of: try address("server.local"), own: mine).opensHere == nil)
        // A device no server runs on is handed no addresses, and has no way.
        #expect(CodePlace(of: try address("10.0.0.2")).opensHere == nil)
        #expect(CodePlace(of: try address("127.0.0.1")).opensHere == nil)
    }

    /// The loopback is this machine whatever the system lists.
    @Test(arguments: ["127.0.0.1", "127.0.0.9:8080", "localhost", "[::1]"])
    func theLoopbackIsThisMachine(typed: String) throws {
        let server = try address(typed)
        #expect(server.isOf(thisMachine: Machine()))
        #expect(CodePlace(of: server, own: Machine()).opensHere?.host == "localhost")
    }

    @Test(arguments: ["https://127.0.0.1", "https://server.example.com", "10.0.0.2", "1270.0.0.1.local", "127.local"])
    func whatIsNotThisMachineIsNot(typed: String) throws {
        #expect(!(try address(typed)).isOf(thisMachine: Machine()))
    }
}
