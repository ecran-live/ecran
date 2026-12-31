import Domain
import EcranServer
import Testing

/// The machine's own addresses, as its system lists them. Nothing is sent.
@Suite struct SystemAddressesTests {
    private let own: any OwnAddresses = SystemAddresses()

    @Test func theLoopbackIsOneOfThem() {
        #expect(own.holds("127.0.0.1"))
        #expect(own.holds("::1"))
        // The same address, written another way.
        #expect(own.holds("0:0:0:0:0:0:0:1"))
    }

    /// Addresses kept for documents, which no machine has.
    @Test(arguments: ["192.0.2.10", "198.51.100.7", "2001:db8::1"])
    func anAddressOfNobodysIsNot(numbers: String) {
        #expect(!own.holds(numbers))
    }

    @Test(arguments: ["", "localhost", "server.local", "127.0.0.1:32726", "127.0.0", "[::1]", "10.0.0.2 "])
    func whatIsNoAddressInNumbersIsNone(text: String) {
        #expect(!own.holds(text))
    }
}
