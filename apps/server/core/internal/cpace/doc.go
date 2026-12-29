// Package cpace is the pairing's proof: CPace on X25519 with SHA-512
// (draft-irtf-cfrg-cpace, the suite CPACE-X25519-SHA512), in which a device
// and the server each show the other that they hold the same short code
// without sending it, and come out with a key nobody between them has.
//
// The package is pure: it reads no clock and no disk, and the random bytes
// of a side's scalar are handed in. It holds both sides, the device's too,
// so that the two are held to the draft's vectors and to each other; an
// app's own code for the device's side is held to the same vectors.
//
// What Go lacks of the suite is one function, the map onto the curve
// (map.go), over arithmetic copied from Go itself (the folder field).
package cpace
