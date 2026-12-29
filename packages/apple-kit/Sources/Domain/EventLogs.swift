/// One log that is several: each line goes to all of them, in order.
public struct EventLogs: EventLog {
    private let logs: [any EventLog]

    public init(_ logs: [any EventLog]) {
        self.logs = logs
    }

    public func note(_ text: String) {
        for log in logs { log.note(text) }
    }
}
