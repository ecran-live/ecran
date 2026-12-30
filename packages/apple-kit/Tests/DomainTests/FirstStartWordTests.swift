import Domain
import Testing

/// A first start's word, as somebody types it: held to its shape before
/// anything is asked with it, since an ask is one of the server's few
/// tries.
@Suite struct FirstStartWordTests {
    private let written = "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"
    private let plain = "ABCDEFGH23456723ABCDEFGH23456723"

    @Test(arguments: ["ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723", "ABCDEFGH23456723ABCDEFGH23456723", "abcd-efgh-2345-6723-abcd-efgh-2345-6723",
                      "abcd efgh 2345 6723 ABCD EFGH 2345 6723", " ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723\n", "\tAbCdEfGh23456723aBcDeFgH23456723\r\n"])
    func aWordIsTheSameHoweverItIsTyped(typed: String) throws {
        let word = try #require(FirstStartWord(typed: typed))
        #expect(word.plain == plain && word.written == written)
    }

    /// A slip of the hand costs no try: it is no word.
    @Test(arguments: ["", "ABCD", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-672", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-67233",
                      "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6721", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6720", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6728",
                      "ABCD_EFGH_2345_6723_ABCD_EFGH_2345_6723", "ÀBCD-EFGH-2345-6723-ABCD-EFGH-2345-6723", "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-672З",
                      "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-672?", "https://192.0.2.10:32726/?word=ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"])
    func whatIsNoWholeWordIsNone(typed: String) {
        #expect(FirstStartWord(typed: typed) == nil)
    }

    @Test func printedItSaysNothingOfWhatItHolds() throws {
        let word = try #require(FirstStartWord(typed: written))
        var dumped = ""
        dump(word, to: &dumped)
        let said = "\(word) \(String(reflecting: word)) \(String(describing: [word])) \(dumped)"
        #expect(!said.contains("ABCD") && !said.contains("2345"))
        #expect("\(word)" == "a first start's word")
    }
}
