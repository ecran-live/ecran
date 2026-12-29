// Package qjs is QuickJS-NG, a JavaScript interpreter, as Go source that a
// tool made from the interpreter's own build for WebAssembly. qjs.go is that
// source and is never edited: README.md says what it is made from and how,
// and make.go makes it.
package qjs

//go:generate go run make.go
