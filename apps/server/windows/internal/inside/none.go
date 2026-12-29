//go:build !(release && windows && (amd64 || arm64))

// Package inside is the server the app carries: in a release's setup, the
// release's own program for the processor, byte for byte; in any other
// build, none.
package inside

// Server is empty in a build that is no release's: such an app starts the
// server it finds beside itself, and installs nothing.
var Server []byte
