// Package web is the server as it is reached over HTTP: the limits on a
// connection, the guards every request passes, the doors a route stands
// behind, the contract's routes under /v1, and the owner's own page.
//
// Nothing here decides anything about an owner or a password: it reads a
// request, calls an act, and writes what came of it.
package web
