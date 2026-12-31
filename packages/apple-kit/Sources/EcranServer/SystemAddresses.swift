import Domain
import Foundation

/// This machine's own addresses, read from the system's list of its
/// network interfaces at each ask. Nothing is sent to anybody: the list is
/// the system's own, and a sandboxed app is handed it.
public struct SystemAddresses: OwnAddresses {
    public init() {}

    /// Whether an address in numbers is one this machine has now. An
    /// address is compared by its bytes, so that one written another way
    /// (`fd00:0:0:0:0:0:0:1`) is still the same; an IPv6 address's zone
    /// (`%en0`) is let go.
    public func holds(_ numbers: String) -> Bool {
        guard let asked = Self.bytes(of: numbers) else { return false }
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return false }
        defer { freeifaddrs(first) }
        var at = first
        while let one = at {
            if let address = one.pointee.ifa_addr, Self.bytes(of: address) == asked { return true }
            at = one.pointee.ifa_next
        }
        return false
    }

    private static func bytes(of numbers: String) -> [UInt8]? {
        let plain = numbers.split(separator: "%", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? numbers
        var four = in_addr()
        if inet_pton(AF_INET, plain, &four) == 1 { return withUnsafeBytes(of: &four) { Array($0) } }
        var sixteen = in6_addr()
        if inet_pton(AF_INET6, plain, &sixteen) == 1 { return withUnsafeBytes(of: &sixteen) { Array($0) } }
        return nil
    }

    private static func bytes(of address: UnsafeMutablePointer<sockaddr>) -> [UInt8]? {
        switch Int32(address.pointee.sa_family) {
        case AF_INET:
            return address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { withUnsafeBytes(of: &$0.pointee.sin_addr) { Array($0) } }
        case AF_INET6:
            return address.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { withUnsafeBytes(of: &$0.pointee.sin6_addr) { Array($0) } }
        default:
            return nil
        }
    }
}
