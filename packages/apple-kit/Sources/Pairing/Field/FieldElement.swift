// Copyright (c) 2017 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// licence that can be found in the LICENSE file beside it.

// Go's own arithmetic modulo 2^255 - 19, written in Swift: the part of it
// that the map onto the curve (`../Map.swift`) stands on. What is Go's, and
// what holds this to it, is in the README beside it.
//
// No value decides a branch or an index here, so that a sum takes the same
// time whatever it is given: what the map is given is made from a pairing's
// code. Every operation on a limb wraps (&+, &-, &*, <<), as Go's do; one
// that traps would be a branch on the value.

/// A number modulo 2^255 - 19, in five limbs of 51 bits, the least first.
/// A limb may run a little over 51 bits between two operations.
struct FieldElement {
    var l0: UInt64, l1: UInt64, l2: UInt64, l3: UInt64, l4: UInt64

    static let zero = FieldElement(l0: 0, l1: 0, l2: 0, l3: 0, l4: 0)
    static let one = FieldElement(l0: 1, l1: 0, l2: 0, l3: 0, l4: 0)
    static let maskLow51Bits: UInt64 = (1 << 51) - 1
}

// MARK: Go's fe_generic.go

/// A product of two limbs, and a sum of such products.
private struct Wide {
    var lo: UInt64, hi: UInt64
}

@inline(__always) private func mul(_ a: UInt64, _ b: UInt64) -> Wide {
    let (hi, lo) = a.multipliedFullWidth(by: b)
    return Wide(lo: lo, hi: hi)
}

@inline(__always) private func addMul(_ v: Wide, _ a: UInt64, _ b: UInt64) -> Wide {
    let (hi, lo) = a.multipliedFullWidth(by: b)
    let sum = lo &+ v.lo
    // The carry out of the sum, from its bits (as Go's `bits.Add64` has it):
    // a Bool turned into a number by `?:` is a branch in a debug build.
    let carry = ((lo & v.lo) | ((lo | v.lo) & ~sum)) >> 63
    return Wide(lo: sum, hi: hi &+ v.hi &+ carry)
}

@inline(__always) private func mul19(_ v: UInt64) -> UInt64 {
    v &+ ((v &+ (v << 3)) << 1)
}

@inline(__always) private func addMul19(_ v: Wide, _ a: UInt64, _ b: UInt64) -> Wide {
    addMul(v, mul19(a), b)
}

@inline(__always) private func addMul38(_ v: Wide, _ a: UInt64, _ b: UInt64) -> Wide {
    addMul(v, mul19(a), b &* 2)
}

@inline(__always) private func shiftRightBy51(_ a: Wide) -> UInt64 {
    (a.hi << (64 - 51)) | (a.lo >> 51)
}

extension FieldElement {
    /// Five products' sums brought back to limbs.
    private static func reduceWide(_ r0: Wide, _ r1: Wide, _ r2: Wide, _ r3: Wide, _ r4: Wide) -> FieldElement {
        let m = maskLow51Bits
        let c0 = shiftRightBy51(r0), c1 = shiftRightBy51(r1), c2 = shiftRightBy51(r2)
        let c3 = shiftRightBy51(r3), c4 = shiftRightBy51(r4)
        let rr0 = (r0.lo & m) &+ mul19(c4)
        let rr1 = (r1.lo & m) &+ c0
        let rr2 = (r2.lo & m) &+ c1
        let rr3 = (r3.lo & m) &+ c2
        let rr4 = (r4.lo & m) &+ c3
        return FieldElement(l0: (rr0 & m) &+ mul19(rr4 >> 51),
                            l1: (rr1 & m) &+ (rr0 >> 51),
                            l2: (rr2 & m) &+ (rr1 >> 51),
                            l3: (rr3 & m) &+ (rr2 >> 51),
                            l4: (rr4 & m) &+ (rr3 >> 51))
    }

    static func * (a: FieldElement, b: FieldElement) -> FieldElement {
        let (a0, a1, a2, a3, a4) = (a.l0, a.l1, a.l2, a.l3, a.l4)
        let (b0, b1, b2, b3, b4) = (b.l0, b.l1, b.l2, b.l3, b.l4)
        var r0 = mul(a0, b0)
        r0 = addMul19(r0, a1, b4); r0 = addMul19(r0, a2, b3); r0 = addMul19(r0, a3, b2); r0 = addMul19(r0, a4, b1)
        var r1 = mul(a0, b1)
        r1 = addMul(r1, a1, b0); r1 = addMul19(r1, a2, b4); r1 = addMul19(r1, a3, b3); r1 = addMul19(r1, a4, b2)
        var r2 = mul(a0, b2)
        r2 = addMul(r2, a1, b1); r2 = addMul(r2, a2, b0); r2 = addMul19(r2, a3, b4); r2 = addMul19(r2, a4, b3)
        var r3 = mul(a0, b3)
        r3 = addMul(r3, a1, b2); r3 = addMul(r3, a2, b1); r3 = addMul(r3, a3, b0); r3 = addMul19(r3, a4, b4)
        var r4 = mul(a0, b4)
        r4 = addMul(r4, a1, b3); r4 = addMul(r4, a2, b2); r4 = addMul(r4, a3, b1); r4 = addMul(r4, a4, b0)
        return reduceWide(r0, r1, r2, r3, r4)
    }

    func squared() -> FieldElement {
        let (l0, l1, l2, l3, l4) = (self.l0, self.l1, self.l2, self.l3, self.l4)
        var r0 = mul(l0, l0)
        r0 = addMul38(r0, l1, l4); r0 = addMul38(r0, l2, l3)
        var r1 = mul(l0 &* 2, l1)
        r1 = addMul38(r1, l2, l4); r1 = addMul19(r1, l3, l3)
        var r2 = mul(l0 &* 2, l2)
        r2 = addMul(r2, l1, l1); r2 = addMul38(r2, l3, l4)
        var r3 = mul(l0 &* 2, l3)
        r3 = addMul(r3, l1 &* 2, l2); r3 = addMul19(r3, l4, l4)
        var r4 = mul(l0 &* 2, l4)
        r4 = addMul(r4, l1 &* 2, l3); r4 = addMul(r4, l2, l2)
        return Self.reduceWide(r0, r1, r2, r3, r4)
    }

    /// Squared `n` times over, `n` being no secret.
    func squared(times n: Int) -> FieldElement {
        var v = self
        for _ in 0..<n { v = v.squared() }
        return v
    }

    /// Each limb's bits over 51 carried into the next.
    private func carryPropagated() -> FieldElement {
        let m = Self.maskLow51Bits
        return FieldElement(l0: (l0 & m) &+ mul19(l4 >> 51),
                            l1: (l1 & m) &+ (l0 >> 51),
                            l2: (l2 & m) &+ (l1 >> 51),
                            l3: (l3 & m) &+ (l2 >> 51),
                            l4: (l4 & m) &+ (l3 >> 51))
    }

    // MARK: Go's fe.go

    /// The one way of writing the number, below 2^255 - 19.
    private func reduced() -> FieldElement {
        var v = carryPropagated()
        var c = (v.l0 &+ 19) >> 51
        c = (v.l1 &+ c) >> 51
        c = (v.l2 &+ c) >> 51
        c = (v.l3 &+ c) >> 51
        c = (v.l4 &+ c) >> 51
        let m = Self.maskLow51Bits
        v.l0 &+= 19 &* c
        v.l1 &+= v.l0 >> 51
        v.l0 &= m
        v.l2 &+= v.l1 >> 51
        v.l1 &= m
        v.l3 &+= v.l2 >> 51
        v.l2 &= m
        v.l4 &+= v.l3 >> 51
        v.l3 &= m
        v.l4 &= m
        return v
    }

    static func + (a: FieldElement, b: FieldElement) -> FieldElement {
        FieldElement(l0: a.l0 &+ b.l0, l1: a.l1 &+ b.l1, l2: a.l2 &+ b.l2, l3: a.l3 &+ b.l3, l4: a.l4 &+ b.l4)
            .carryPropagated()
    }

    static func - (a: FieldElement, b: FieldElement) -> FieldElement {
        FieldElement(l0: (a.l0 &+ 0xFFFFFFFFFFFDA) &- b.l0,
                     l1: (a.l1 &+ 0xFFFFFFFFFFFFE) &- b.l1,
                     l2: (a.l2 &+ 0xFFFFFFFFFFFFE) &- b.l2,
                     l3: (a.l3 &+ 0xFFFFFFFFFFFFE) &- b.l3,
                     l4: (a.l4 &+ 0xFFFFFFFFFFFFE) &- b.l4).carryPropagated()
    }

    static prefix func - (a: FieldElement) -> FieldElement { .zero - a }

    /// 1/z, as z^(p-2); 0 for 0. Go's own chain, step for step.
    func inverted() -> FieldElement {
        let z = self
        var t1 = z.squared()           // 2
        var t = t1.squared()           // 4
        t = t.squared()                // 8
        var t2 = t * z                 // 9
        let z11 = t2 * t1              // 11
        t = z11.squared()              // 22
        var t0 = t * t2                // 31 = 2^5 - 2^0
        t = t0.squared(times: 5)       // 2^10 - 2^5
        t2 = t * t0                    // 2^10 - 1
        t = t2.squared(times: 5)       // 2^15 - 2^5
        t0 = t * t0                    // 2^15 - 1
        t = t0.squared(times: 15)      // 2^30 - 2^15
        t1 = t * t0                    // 2^30 - 1
        t = t1.squared(times: 30)      // 2^60 - 2^30
        t0 = t * t1                    // 2^60 - 1
        t = t0.squared(times: 60)      // 2^120 - 2^60
        t1 = t * t0                    // 2^120 - 1
        t = t1.squared(times: 120)     // 2^240 - 2^120
        t = t * t1                     // 2^240 - 1
        t = t.squared(times: 10)       // 2^250 - 2^10
        t = t * t2                     // 2^250 - 1
        t = t.squared(times: 5)        // 2^255 - 2^5
        return t * z11                 // 2^255 - 21
    }

    /// x^((p-5)/8).
    func pow22523() -> FieldElement {
        let x = self
        var t0 = x.squared()          // x^2
        var t1 = x * t0               // x^3
        t0 = t1.squared()             // x^6
        t0 = t0.squared()             // x^12
        t0 = t1 * t0                  // x^15
        t0 = t0.squared()             // x^30
        t0 = x * t0                   // x^31 = 2^5 - 1
        t1 = t0.squared(times: 5)     // 2^10 - 2^5
        t1 = t1 * t0                  // 2^10 - 1
        var t2 = t1.squared(times: 5) // 2^15 - 2^5
        t0 = t2 * t0                  // 2^15 - 1
        t2 = t0.squared(times: 15)    // 2^30 - 2^15
        t2 = t2 * t0                  // 2^30 - 1
        t0 = t2.squared(times: 30)    // 2^60 - 2^30
        t0 = t0 * t2                  // 2^60 - 1
        t2 = t0.squared(times: 60)    // 2^120 - 2^60
        t2 = t2 * t0                  // 2^120 - 1
        t0 = t2.squared(times: 120)   // 2^240 - 2^120
        t0 = t0 * t2                  // 2^240 - 1
        t0 = t0.squared(times: 10)    // 2^250 - 2^10
        t0 = t0 * t1                  // 2^250 - 1
        t0 = t0.squared(times: 2)     // 2^252 - 4
        return t0 * x                 // 2^252 - 3
    }

    /// x times a small number.
    func times(_ y: UInt32) -> FieldElement {
        func mul51(_ a: UInt64, _ b: UInt32) -> (lo: UInt64, hi: UInt64) {
            let (mh, ml) = a.multipliedFullWidth(by: UInt64(b))
            return (ml & Self.maskLow51Bits, (mh << 13) | (ml >> 51))
        }
        let x0 = mul51(l0, y), x1 = mul51(l1, y), x2 = mul51(l2, y), x3 = mul51(l3, y), x4 = mul51(l4, y)
        return FieldElement(l0: x0.lo &+ 19 &* x4.hi, l1: x1.lo &+ x0.hi, l2: x2.lo &+ x1.hi,
                            l3: x3.lo &+ x2.hi, l4: x4.lo &+ x3.hi)
    }

    /// From 32 bytes, little-endian; the topmost bit is passed over.
    init(bytes x: [UInt8]) {
        precondition(x.count == 32)
        func le64(_ at: Int) -> UInt64 {
            var v: UInt64 = 0
            for i in 0..<8 { v |= UInt64(x[at + i]) << (8 * UInt64(i)) }
            return v
        }
        let m = Self.maskLow51Bits
        l0 = le64(0) & m
        l1 = (le64(6) >> 3) & m
        l2 = (le64(12) >> 6) & m
        l3 = (le64(19) >> 1) & m
        l4 = (le64(24) >> 12) & m
    }

    /// The canonical 32 bytes, little-endian.
    var bytes: [UInt8] {
        let t = reduced()
        let u0 = (t.l1 << 51) | t.l0
        let u1 = (t.l2 << (102 - 64)) | (t.l1 >> (64 - 51))
        let u2 = (t.l3 << (153 - 128)) | (t.l2 >> (128 - 102))
        let u3 = (t.l4 << (204 - 192)) | (t.l3 >> (192 - 153))
        var out = [UInt8](repeating: 0, count: 32)
        for (word, u) in [u0, u1, u2, u3].enumerated() {
            for i in 0..<8 { out[word * 8 + i] = UInt8(truncatingIfNeeded: u >> (8 * UInt64(i))) }
        }
        return out
    }

    /// 1 where the two are the same number, else 0, in the same time.
    func equal(_ u: FieldElement) -> Int {
        let a = bytes, b = u.bytes
        var diff: UInt8 = 0
        for i in 0..<32 { diff |= a[i] ^ b[i] }
        // 1 when diff is 0: (diff - 1) has its top bit set only then.
        return Int((UInt32(diff) &- 1) >> 31)
    }

    /// a where cond is 1, b where it is 0, in the same time.
    static func select(_ a: FieldElement, _ b: FieldElement, _ cond: Int) -> FieldElement {
        let m = ~(UInt64(truncatingIfNeeded: cond) &- 1)
        return FieldElement(l0: (m & a.l0) | (~m & b.l0), l1: (m & a.l1) | (~m & b.l1), l2: (m & a.l2) | (~m & b.l2),
                            l3: (m & a.l3) | (~m & b.l3), l4: (m & a.l4) | (~m & b.l4))
    }
}
