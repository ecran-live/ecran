import Domain
import Foundation
import Network

/// The way to the network this device has now, as iOS says it: whether
/// it is one iOS calls expensive, which is the device's own mobile data
/// and another phone's hotspot. Asked when a play begins
/// (`MobileDataModel`), and of nothing else: not which network it is,
/// not its name, not where the device is.
///
/// iOS is listened to from the app's start, so that the answer is there
/// when the first play asks; until iOS has said anything the way is
/// taken as not expensive, and nothing is asked.
final class ThePath: NetworkPath, @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let lock = NSLock()
    private var expensive = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            lock.withLock { self.expensive = path.status == .satisfied && path.isExpensive }
        }
        monitor.start(queue: DispatchQueue(label: "live.ecran.path", qos: .utility))
    }

    deinit {
        monitor.cancel()
    }

    func isExpensive() -> Bool {
        lock.withLock { expensive }
    }
}
