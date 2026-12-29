package field

// This file is the server's own, and the one place the copy departs from Go's
// package: there, a multiplication is written in assembly for one processor
// and in Go for the others. Here it is the one written in Go, everywhere.

func feMul(v, x, y *Element) { feMulGeneric(v, x, y) }
