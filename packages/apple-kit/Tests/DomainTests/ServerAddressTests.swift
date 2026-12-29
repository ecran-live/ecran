import Domain
import Testing

/// An address as somebody types it, and which ones may be asked over plain
/// HTTP.
@Suite struct ServerAddressTests {
    @Test(arguments: [
        ("10.0.0.2", "http://10.0.0.2:32726", "10.0.0.2"),
        ("  10.0.0.2 ", "http://10.0.0.2:32726", "10.0.0.2"),
        ("10.0.0.2:8080", "http://10.0.0.2:8080", "10.0.0.2:8080"),
        ("http://10.0.0.2:32726/devices?x=1", "http://10.0.0.2:32726", "10.0.0.2"),
        ("172.16.0.9", "http://172.16.0.9:32726", "172.16.0.9"),
        ("172.31.0.9", "http://172.31.0.9:32726", "172.31.0.9"),
        ("127.0.0.1", "http://127.0.0.1:32726", "127.0.0.1"),
        ("Server", "http://server:32726", "server"),
        ("server.local", "http://server.local:32726", "server.local"),
        ("[fd00::1]", "http://[fd00::1]:32726", "[fd00::1]"),
        ("https://server.example.com", "https://server.example.com", "server.example.com"),
        ("HTTPS://server.example.com:8443/", "https://server.example.com:8443", "server.example.com:8443"),
        ("https://192.0.2.10", "https://192.0.2.10", "192.0.2.10"),
    ]) func isTakenAsItIsTyped(typed: String, text: String, shown: String) throws {
        let address = try ServerAddress(typed: typed)
        #expect(address.text == text && address.shown == shown)
        #expect(try ServerAddress(typed: address.text) == address)
        #expect(address.url("/v1/server")?.absoluteString == text + "/v1/server")
    }

    /// The system refuses these over plain HTTP before anything is sent, so
    /// the page says what they need instead of that nothing answers.
    @Test(arguments: ["192.0.2.10", "100.64.0.1", "172.32.0.1", "172.15.0.1", "server.example.com", "http://server.example.com:32726",
                      "[2001:db8::1]", "10.example.com"])
    func anAddressOutsideTheHomeNeedsHTTPS(typed: String) {
        #expect { try ServerAddress(typed: typed) } throws: {
            if case .needsHTTPS? = $0 as? ServerAddress.Fault { return true }
            return false
        }
    }

    @Test(arguments: ["", "   ", "ftp://10.0.0.2", "ecran://10.0.0.2", "http://", "10.0.0.2:0", "10.0.0.2:70000", "10.0.0.2:port", "two words",
                      "user:word@10.0.0.2", "http://user@10.0.0.2", "10.0.0.2\n.example.com", "a_b", "[fd00::1", ".local"])
    func whatIsNoAddressIsNotTaken(typed: String) {
        #expect(throws: ServerAddress.Fault.notAnAddress) { try ServerAddress(typed: typed) }
    }
}
