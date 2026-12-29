import CryptoKit
@testable import Pairing
import Testing

/// The map onto the curve, beyond the draft's one vector of it.
@Suite struct MapTests {
    private let one = FieldElement.one
    private var a: FieldElement { one.times(curveA) }

    /// 32 bytes that are the same at every run.
    private func input(_ n: Int) -> [UInt8] {
        Array(SHA256.hash(data: Array("an input of the map's, \(n)".utf8)))
    }

    /// Whether u^3 + A u^2 + u is a square, nothing being one: whether there
    /// is a point of the curve there, and not of its twist.
    private func isOnTheCurve(_ u: FieldElement) -> Bool {
        let right = (u + a) * u.squared() + u
        let symbol = right.pow22523().squared(times: 2) * right.squared()
        return symbol.equal(one) == 1 || symbol.equal(.zero) == 1
    }

    @Test func whateverTheMapIsGivenItGivesAPointOfTheCurve() {
        var kept = 0, turned = 0
        for n in 0..<4000 {
            let r = input(n)
            let u = FieldElement(bytes: elligator2(r))
            #expect(isOnTheCurve(u), "input \(n)")
            // Which of the map's two it was: -A / (1 + 2 r^2), or the other.
            let square = FieldElement(bytes: r).squared()
            let v = -(a * (square + square + one).inverted())
            if u.equal(v) == 1 { kept += 1 }
            if u.equal(-(v + a)) == 1 { turned += 1 }
        }
        // One input in two needs the second: a map that had lost either
        // would give points of the twist.
        #expect(kept + turned == 4000)
        #expect(kept > 1000)
        #expect(turned > 1000)
    }

    @Test func theNumbersAtTheEndsAreMappedToo() {
        let ff = [UInt8](repeating: 0xFF, count: 30)
        let zero = [UInt8](repeating: 0, count: 32)
        let ends: [[UInt8]] = [
            zero,
            [1] + zero.dropFirst(),
            [0xEC] + ff + [0x7F],  // p - 1
            [0xED] + ff + [0x7F],  // p, which is 0
            [0xFF] + ff + [0x7F],
            [0xFF] + ff + [0xFF],
        ]
        for r in ends { #expect(isOnTheCurve(FieldElement(bytes: elligator2(r)))) }
        // Nothing is mapped to the point (0, 0), which is of low order: a
        // pairing that met it would end there, and no hash is expected to.
        #expect(elligator2(zero) == zero)
        #expect(elligator2(ends[3]) == elligator2(zero))
        #expect(elligator2(ends[2]) == elligator2(ends[1]))
    }

    @Test func theTopmostBitIsPassedOver() {
        for n in 0..<16 {
            var r = input(n)
            let u = elligator2(r)
            r[31] ^= 0x80
            #expect(elligator2(r) == u)
        }
    }
}
