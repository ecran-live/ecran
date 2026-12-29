/// The A of Curve25519: v^2 = u^3 + A u^2 + u.
let curveA: UInt32 = 486_662

/// The draft's map onto Curve25519 (its appendix A.5, which is RFC 9380's
/// Elligator 2 with the non-square 2, giving the u-coordinate alone): 32
/// bytes in, a point's u-coordinate out. The topmost bit is passed over, as
/// RFC 7748 reads a u-coordinate.
///
/// The draft asks that it take the same time whatever it is given, since
/// what it is given is made from the code. There is no branch on a value
/// here, and none in the arithmetic underneath.
func elligator2(_ r32: [UInt8]) -> [UInt8] {
    let one = FieldElement.one
    let a = one.times(curveA)
    let r = FieldElement(bytes: r32)
    // v = -A / (1 + 2 r^2). The divisor is never zero: -1/2 is no square.
    let square = r.squared()
    let v = -(a * (square + square + one).inverted())
    // gx = v^3 + A v^2 + v, the curve's right-hand side at v.
    let gx = (v + a) * v.squared() + v
    // e = gx^((p-1)/2) = (gx^((p-5)/8))^4 gx^2: one where gx is a square.
    let e = gx.pow22523().squared(times: 2) * gx.squared()
    // u = v where gx is a square, and -v - A where it is not.
    return FieldElement.select(v, -(v + a), e.equal(one)).bytes
}
