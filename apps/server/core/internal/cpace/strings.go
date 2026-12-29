package cpace

// The draft's ways of putting strings together (its section 6.3 and
// appendix A): each part goes with its length before it, so that no two
// lists of parts are written the same.

// prependLen is a string with its length before it, seven bits a byte, the
// least first.
func prependLen(data []byte) []byte {
	n := len(data)
	out := make([]byte, 0, len(data)+2)
	for {
		if n < 128 {
			out = append(out, byte(n))
		} else {
			out = append(out, byte(n&0x7f)|0x80)
		}
		n >>= 7
		if n == 0 {
			break
		}
	}
	return append(out, data...)
}

// lvCat is the parts one after another, each with its length.
func lvCat(parts ...[]byte) []byte {
	var out []byte
	for _, part := range parts {
		out = append(out, prependLen(part)...)
	}
	return out
}

// generatorString is what the generator is hashed from. The zeros fill the
// hash's first block, so that the code's length does not show in how much
// is hashed.
func generatorString(dsi, prs, ci, sid []byte, blockBytes int) []byte {
	zeros := max(0, blockBytes-1-len(prependLen(prs))-len(prependLen(dsi)))
	return lvCat(dsi, prs, make([]byte, zeros), ci, sid)
}

// transcript is the two messages as both sides saw them, the one that asks
// first.
func transcript(ya, ada, yb, adb []byte) []byte {
	return append(lvCat(ya, ada), lvCat(yb, adb)...)
}
