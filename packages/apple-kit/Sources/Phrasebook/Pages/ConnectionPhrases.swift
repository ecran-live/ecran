/// The connection's numbers, in the small panel of their own: for
/// whoever runs the server, apart from what the household reads. The
/// headings are worded here; what the downloader says it waits on and
/// a release's name are shown as they are.
public protocol ConnectionPhrases: Sendable {
    /// The panel's heading.
    var connection: String { get }
    var version: String { get }
    var waitingOn: String { get }
    var speed: String { get }
    var nothingArriving: String { get }
    var serverAnsweredIn: String { get }
    var ahead: String { get }
    var onThisDevice: String { get }
    /// "the whole file, 1.8 GB".
    func theWholeFile(_ size: String) -> String
    /// "47 MB of 1.8 GB".
    func part(_ local: String, of size: String) -> String
    var connections: String { get }
    /// "3, 1 hung".
    func connections(_ count: Int, hung: Int) -> String
    var stalls: String { get }
}
