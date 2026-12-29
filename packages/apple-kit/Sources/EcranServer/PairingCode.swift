/// The code a device shows to be paired: eight digits, made here and never
/// sent (docs/spec/pairing.md).
enum PairingCode {
    static func make(using generator: inout some RandomNumberGenerator) -> String {
        while true {
            let digits = String(Int.random(in: 0..<100_000_000, using: &generator))
            let code = String(repeating: "0", count: 8 - digits.utf8.count) + digits
            if !isOneSomebodyWouldTry(code) { return code }
        }
    }

    /// The twelve a person would try first, which the server takes from
    /// nobody: a device that showed one could never be paired.
    static func isOneSomebodyWouldTry(_ code: String) -> Bool {
        code == "12345678" || code == "87654321" || Set(code).count == 1
    }
}
