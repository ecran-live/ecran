package cpace

import (
	"crypto/sha512"

	"ecran.live/server/internal/cpace/field"
)

// dsi names the suite in everything that is hashed.
const dsi = "CPace255"

// curveA is the A of Curve25519: v^2 = u^3 + A u^2 + u.
const curveA = 486662

// elligator2 is the draft's map onto Curve25519 (its appendix A.5, which is
// RFC 9380's Elligator 2 with the non-square 2, giving the u-coordinate
// alone): 32 bytes in, a point's u-coordinate out.
//
// The draft asks that it take the same time whatever it is given, since what
// it is given is made from the code. Every step here does: there is no
// branch on a value, and the arithmetic underneath has none either.
func elligator2(r32 []byte) []byte {
	var r, t, v, v2, gx, e, other field.Element
	one := new(field.Element).One()
	a := new(field.Element).Mult32(one, curveA)
	// The topmost bit is passed over, as RFC 7748 reads a u-coordinate.
	if _, err := r.SetBytes(r32); err != nil {
		panic("cpace: the map is given 32 bytes")
	}
	// v = -A / (1 + 2 r^2). The divisor is never zero: -1/2 is no square.
	t.Square(&r)
	t.Add(&t, &t)
	t.Add(&t, one)
	t.Invert(&t)
	v.Multiply(a, &t)
	v.Negate(&v)
	// gx = v^3 + A v^2 + v, the curve's right-hand side at v.
	v2.Square(&v)
	gx.Add(&v, a)
	gx.Multiply(&gx, &v2)
	gx.Add(&gx, &v)
	// e = gx^((p-1)/2) = (gx^((p-5)/8))^4 gx^2: one where gx is a square.
	e.Pow22523(&gx)
	e.Square(&e)
	e.Square(&e)
	t.Square(&gx)
	e.Multiply(&e, &t)
	// u = v where gx is a square, and -v - A where it is not.
	other.Add(&v, a)
	other.Negate(&other)
	v.Select(&v, &other, e.Equal(one))
	return v.Bytes()
}

// generator is the point both sides start from: the code, the channel and
// the session hashed, and the hash mapped onto the curve.
func generator(prs, ci, sid []byte) []byte {
	sum := sha512.Sum512(generatorString([]byte(dsi), prs, ci, sid, sha512.BlockSize))
	return elligator2(sum[:32])
}
