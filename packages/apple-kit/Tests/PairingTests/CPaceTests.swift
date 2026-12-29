@testable import Pairing
import Testing

/// The draft's own vectors.
@Suite struct CPaceTests {
    private let vectors: DraftVectors

    init() throws { vectors = try DraftVectors.read() }

    @Test func stringsArePutTogetherAsTheDraftHasThem() {
        let strings = vectors.strings
        for row in strings.prepend_len { #expect(Strings.prependLen(row.data.bytes) == row.out.bytes) }
        for row in strings.lv_cat { #expect(Strings.lvCat(row.parts.map(\.bytes)) == row.out.bytes) }
        for row in strings.transcript {
            let out = Strings.transcript(ya: row.ya.bytes, ada: row.ada.bytes, yb: row.yb.bytes, adb: row.adb.bytes)
            #expect(out == row.out.bytes)
        }
        #expect(!strings.prepend_len.isEmpty && !strings.lv_cat.isEmpty && !strings.transcript.isEmpty)
    }

    @Test func theGeneratorIsTheDrafts() {
        let g = vectors.generator
        let string = Strings.generator(dsi: CPace.dsi, prs: g.prs.bytes, ci: g.ci.bytes, sid: g.sid.bytes,
                                       blockBytes: 128)
        #expect(string == g.string.bytes)
        #expect(elligator2(Array(g.hash.bytes.prefix(32))) == g.point.bytes)
        #expect(CPace.generator(prs: g.prs.bytes, ci: g.ci.bytes, sid: g.sid.bytes) == g.point.bytes)
    }

    @Test func theExchangeIsTheDrafts() throws {
        let x = vectors.exchange
        let point = vectors.generator.point.bytes
        #expect(try CPace.multiply(x.ya.bytes, point) == x.Ya.bytes)
        #expect(try CPace.multiply(x.yb.bytes, point) == x.Yb.bytes)
        #expect(try CPace.multiply(x.ya.bytes, x.Yb.bytes) == x.K.bytes)
        #expect(try CPace.multiply(x.yb.bytes, x.Ya.bytes) == x.K.bytes)
        let isk = CPace.intermediateKey(sid: vectors.generator.sid.bytes, k: x.K.bytes, ya: x.Ya.bytes,
                                        ada: x.ada.bytes, yb: x.Yb.bytes, adb: x.adb.bytes)
        #expect(isk == x.ISK.bytes)
    }

    /// Of the draft's twelve points, seven give nothing whatever the
    /// scalar: those end a pairing. The other five give what the draft says.
    @Test func aPointOfLowOrderIsRefused() throws {
        let scalar = vectors.low_order.scalar.bytes
        let ask = try PairingAsk(code: "48291357")
        var refused = 0
        for point in vectors.low_order.points {
            if let out = point.out {
                #expect(try CPace.multiply(scalar, point.u.bytes) == out.bytes)
            } else {
                refused += 1
                #expect(throws: PairingError.notAMessage) { try CPace.multiply(scalar, point.u.bytes) }
                #expect(throws: PairingError.notAMessage) {
                    try ask.hear(message: point.u.bytes, proof: [UInt8](repeating: 0, count: 64))
                }
            }
        }
        #expect(refused == 7)
        #expect(vectors.low_order.points.count == 12)
    }
}
