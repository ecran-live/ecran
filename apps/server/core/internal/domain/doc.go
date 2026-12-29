// Package domain holds what the server is about and nothing of how it is
// reached or where it is kept: the owner, a session, the first start, the
// count of failed sign-ins, the code a device is paired by, a device and its
// credential, and the ports the rest is plugged into.
//
// It imports nothing of the server's own and nothing that touches a disk, a
// network or a clock: the time is always handed in.
package domain
