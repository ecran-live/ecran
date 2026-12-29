# Arithmetic modulo 2^255 − 19, Go's own, in Swift

`FieldElement.swift` is a port of two files of Go's standard library,
`fe.go` and `fe_generic.go` of
`crypto/internal/fips140/edwards25519/field`, as Go 1.27 has them: the
functions that the map onto the curve (`../Map.swift`) asks for, with
Go's own steps in Go's own order. `LICENSE` is Go's, under which the
port is used.

It is here because the pairing's proof needs one function CryptoKit
does not offer, that map, and the map has to take the same time
whatever it is given: what it is given is made from the code on the
screen. Go's is the arithmetic Go itself signs and verifies with, and
it is the server's too (`apps/server/core/internal/cpace/field`).

**It is a port, not a copy.** The server's two files are held equal to
Go's, letter for letter, by a test. Nothing can hold Swift to Go that
way, so this is held by what it gives: the contract's vectors
(`packages/contract/vectors`), and a test that whatever the map is
given, it gives a point of the curve.

**What a change here keeps to**: no `if`, no `?:` and no index on a
value, and no operation that traps. A choice is made by a mask
(`select`), a carry is worked out from the bits. Swift makes no
promise of its own about how long a thing takes; this leaves the
compiler nothing to branch on.
