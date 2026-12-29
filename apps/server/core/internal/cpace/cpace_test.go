package cpace

import (
	"bytes"
	"crypto/rand"
	"crypto/sha512"
	"encoding/hex"
	json "encoding/json/v2"
	"math/big"
	"os"
	"testing"
)

// The draft's own vectors, as the contract's package keeps them for every
// app's tests too.
const vectorsFile = "../../../../../packages/contract/vectors/cpace-x25519-sha512.json"

type hexed []byte

func (h *hexed) UnmarshalText(text []byte) error {
	decoded, err := hex.DecodeString(string(text))
	*h = decoded
	return err
}

type vectors struct {
	Strings struct {
		PrependLen []struct {
			Data hexed `json:"data"`
			Out  hexed `json:"out"`
		} `json:"prepend_len"`
		LvCat []struct {
			Parts []hexed `json:"parts"`
			Out   hexed   `json:"out"`
		} `json:"lv_cat"`
		Transcript []struct {
			Ya  hexed `json:"ya"`
			Ada hexed `json:"ada"`
			Yb  hexed `json:"yb"`
			Adb hexed `json:"adb"`
			Out hexed `json:"out"`
		} `json:"transcript"`
	} `json:"strings"`
	Generator struct {
		Prs    hexed `json:"prs"`
		Ci     hexed `json:"ci"`
		Sid    hexed `json:"sid"`
		String hexed `json:"string"`
		Hash   hexed `json:"hash"`
		Point  hexed `json:"point"`
	} `json:"generator"`
	Exchange struct {
		ScalarA hexed `json:"ya"`
		Ada     hexed `json:"ada"`
		Ya      hexed `json:"Ya"`
		ScalarB hexed `json:"yb"`
		Adb     hexed `json:"adb"`
		Yb      hexed `json:"Yb"`
		K       hexed `json:"K"`
		ISK     hexed `json:"ISK"`
	} `json:"exchange"`
	LowOrder struct {
		Scalar hexed `json:"scalar"`
		Points []struct {
			U   hexed  `json:"u"`
			Out *hexed `json:"out"`
		} `json:"points"`
	} `json:"low_order"`
}

func draft(t *testing.T) vectors {
	t.Helper()
	data, err := os.ReadFile(vectorsFile)
	if err != nil {
		t.Fatal(err)
	}
	var v vectors
	if err := json.Unmarshal(data, &v); err != nil {
		t.Fatal(err)
	}
	if len(v.Strings.PrependLen) == 0 || len(v.Generator.Point) != 32 || len(v.Exchange.ISK) != 64 || len(v.LowOrder.Points) != 12 {
		t.Fatalf("the vectors were not read whole: %+v", v)
	}
	return v
}

func same(t *testing.T, what string, got, want []byte) {
	t.Helper()
	if !bytes.Equal(got, want) {
		t.Errorf("%s:\n got  %x\n want %x", what, got, want)
	}
}

func TestTheDraftsStrings(t *testing.T) {
	v := draft(t)
	for _, c := range v.Strings.PrependLen {
		same(t, "prepend_len", prependLen(c.Data), c.Out)
	}
	for _, c := range v.Strings.LvCat {
		parts := make([][]byte, len(c.Parts))
		for i := range c.Parts {
			parts[i] = c.Parts[i]
		}
		same(t, "lv_cat", lvCat(parts...), c.Out)
	}
	for _, c := range v.Strings.Transcript {
		same(t, "transcript", transcript(c.Ya, c.Ada, c.Yb, c.Adb), c.Out)
	}
}

func TestTheDraftsGenerator(t *testing.T) {
	g := draft(t).Generator
	text := generatorString([]byte(dsi), g.Prs, g.Ci, g.Sid, sha512.BlockSize)
	same(t, "the generator's string", text, g.String)
	sum := sha512.Sum512(text)
	same(t, "its hash", sum[:32], g.Hash)
	same(t, "the map of the hash", elligator2(g.Hash), g.Point)
	same(t, "the generator", generator(g.Prs, g.Ci, g.Sid), g.Point)
}

func TestTheDraftsExchange(t *testing.T) {
	v := draft(t)
	g, x := v.Generator, v.Exchange
	ya, err := share(g.Prs, g.Ci, g.Sid, x.ScalarA)
	if err != nil {
		t.Fatal(err)
	}
	same(t, "Ya", ya, x.Ya)
	yb, err := share(g.Prs, g.Ci, g.Sid, x.ScalarB)
	if err != nil {
		t.Fatal(err)
	}
	same(t, "Yb", yb, x.Yb)
	ka, errA := multiply(x.ScalarA, yb)
	kb, errB := multiply(x.ScalarB, ya)
	if errA != nil || errB != nil {
		t.Fatal(errA, errB)
	}
	same(t, "K by the one who asks", ka, x.K)
	same(t, "K by the one who answers", kb, x.K)
	isk := intermediateKey(g.Sid, ka, ya, x.Ada, yb, x.Adb)
	same(t, "ISK", isk[:], x.ISK)
}

// T3: a point of low order gives the same product whatever the scalar, so
// a side that took one would share a key with anybody. Each is refused.
func TestAPointOfLowOrderIsRefused(t *testing.T) {
	low := draft(t).LowOrder
	refused := 0
	for _, point := range low.Points {
		got, err := multiply(low.Scalar, point.U)
		if point.Out == nil {
			refused++
			if err == nil {
				t.Errorf("u %x: taken, and gave %x", point.U, got)
			}
			continue
		}
		if err != nil {
			t.Errorf("u %x: %v", point.U, err)
			continue
		}
		same(t, "a point of full order", got, *point.Out)
	}
	if refused != 7 {
		t.Fatalf("%d points of low order in the vectors", refused)
	}
	sid, scalar := make([]byte, SessionBytes), bytes.Repeat([]byte{7}, ScalarBytes)
	for _, point := range low.Points {
		if point.Out != nil {
			continue
		}
		if _, _, err := Answer("48291357", sid, point.U, scalar); err != ErrMessage {
			t.Errorf("the server answered the point %x: %v", point.U, err)
		}
		if _, err := Hear(sid, scalar, bytes.Repeat([]byte{9}, MessageBytes), point.U); err != ErrMessage {
			t.Errorf("the device heard the point %x: %v", point.U, err)
		}
	}
}

// The map as the draft writes it, by numbers without bound: what the
// constant-time one is held to.
func mapByBig(r32 []byte) []byte {
	p := new(big.Int).Sub(new(big.Int).Lsh(big.NewInt(1), 255), big.NewInt(19))
	a := big.NewInt(curveA)
	le := append([]byte(nil), r32...)
	le[31] &= 0x7f
	for i, j := 0, 31; i < j; i, j = i+1, j-1 {
		le[i], le[j] = le[j], le[i]
	}
	r := new(big.Int).SetBytes(le)
	mod := func(x *big.Int) *big.Int { return x.Mod(x, p) }
	divisor := mod(new(big.Int).Add(big.NewInt(1), new(big.Int).Mul(big.NewInt(2), new(big.Int).Mul(r, r))))
	v := mod(new(big.Int).Mul(new(big.Int).Neg(a), new(big.Int).ModInverse(divisor, p)))
	v2 := mod(new(big.Int).Mul(v, v))
	gx := mod(new(big.Int).Add(new(big.Int).Add(new(big.Int).Mul(v2, v), new(big.Int).Mul(a, v2)), v))
	if new(big.Int).Exp(gx, new(big.Int).Rsh(new(big.Int).Sub(p, big.NewInt(1)), 1), p).Cmp(big.NewInt(1)) != 0 {
		v = mod(new(big.Int).Sub(new(big.Int).Neg(v), a))
	}
	out := v.FillBytes(make([]byte, 32))
	for i, j := 0, 31; i < j; i, j = i+1, j-1 {
		out[i], out[j] = out[j], out[i]
	}
	return out
}

func TestTheMapIsTheDraftsForEveryInput(t *testing.T) {
	p := new(big.Int).Sub(new(big.Int).Lsh(big.NewInt(1), 255), big.NewInt(19))
	little := func(x *big.Int) []byte {
		out := x.FillBytes(make([]byte, 32))
		for i, j := 0, 31; i < j; i, j = i+1, j-1 {
			out[i], out[j] = out[j], out[i]
		}
		return out
	}
	inputs := [][]byte{
		make([]byte, 32),
		little(big.NewInt(1)),
		little(new(big.Int).Sub(p, big.NewInt(1))),
		little(p), // written out of range: read as nothing
		little(new(big.Int).Add(p, big.NewInt(1))),
		bytes.Repeat([]byte{0xff}, 32), // the topmost bit set
		append(bytes.Repeat([]byte{0xff}, 31), 0x7f),
	}
	count := 20000
	if testing.Short() {
		count = 500
	}
	for range count {
		input := make([]byte, 32)
		rand.Read(input)
		inputs = append(inputs, input)
	}
	squares := 0
	for _, input := range inputs {
		got, want := elligator2(input), mapByBig(input)
		if !bytes.Equal(got, want) {
			t.Fatalf("the map of %x:\n got  %x\n want %x", input, got, want)
		}
		// Both branches of the map are walked: where the first try is a
		// point of the curve, and where it is not.
		var first [32]byte
		copy(first[:], mapFirstTry(input))
		if bytes.Equal(got, first[:]) {
			squares++
		}
	}
	if squares < len(inputs)/3 || squares > 2*len(inputs)/3 {
		t.Fatalf("of %d inputs %d took the first try", len(inputs), squares)
	}
}

// mapFirstTry is v = -A / (1 + 2 r^2): what the map gives where that is a
// point of the curve.
func mapFirstTry(r32 []byte) []byte {
	p := new(big.Int).Sub(new(big.Int).Lsh(big.NewInt(1), 255), big.NewInt(19))
	le := append([]byte(nil), r32...)
	le[31] &= 0x7f
	for i, j := 0, 31; i < j; i, j = i+1, j-1 {
		le[i], le[j] = le[j], le[i]
	}
	r := new(big.Int).SetBytes(le)
	divisor := new(big.Int).Add(big.NewInt(1), new(big.Int).Mul(big.NewInt(2), new(big.Int).Mul(r, r)))
	divisor.Mod(divisor, p)
	v := new(big.Int).Mul(big.NewInt(-curveA), new(big.Int).ModInverse(divisor, p))
	v.Mod(v, p)
	out := v.FillBytes(make([]byte, 32))
	for i, j := 0, 31; i < j; i, j = i+1, j-1 {
		out[i], out[j] = out[j], out[i]
	}
	return out
}

func BenchmarkTheMap(b *testing.B) {
	input := bytes.Repeat([]byte{0x42}, 32)
	for b.Loop() {
		elligator2(input)
	}
}

func BenchmarkTheServersAnswer(b *testing.B) {
	sid, scalar := make([]byte, SessionBytes), bytes.Repeat([]byte{0x17}, ScalarBytes)
	asked, _ := Ask("48291357", sid, scalar)
	for b.Loop() {
		_, session, _ := Answer("48291357", sid, asked, scalar)
		session.ServerProof()
		session.DeviceProof()
	}
}
