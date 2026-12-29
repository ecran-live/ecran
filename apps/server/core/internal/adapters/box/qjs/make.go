//go:build ignore

// Makes qjs.go anew from the module beside it: `go generate` in this folder,
// or `go run make.go`. The README says what the file is and why it is kept.
package main

import (
	"bytes"
	"crypto/sha256"
	"fmt"
	"os"
	"os/exec"
)

const (
	// The release's module, and what it has to be: QuickJS-NG 0.18.0's own
	// build for WASI, as its project published it.
	module = "qjs-wasi-reactor.wasm"
	sum    = "8afa5d73287af5573613e15d5e633e91d8e096b40676f424f104087bc1416678"
	// The tool that turns a module into Go source, at its version: run by
	// Go itself, which fetches it and holds it to Go's own record of what
	// that version is. It is in no go.mod of the server's.
	tool = "github.com/ncruces/wasm2go@v0.5.0"
	made = "qjs.go"
	// The module names no most for its memory, so the tool writes
	// WebAssembly's own, 4 GiB. The box's is 1024 pages of 64 KiB: 64 MiB.
	asMade = "\tmaxMem = 65536\n"
	held   = "\tmaxMem = 1024\n"
)

func main() {
	if err := make(); err != nil {
		fmt.Fprintln(os.Stderr, "make:", err)
		os.Exit(1)
	}
}

func make() error {
	given, err := os.ReadFile(module)
	if err != nil {
		return err
	}
	if got := fmt.Sprintf("%x", sha256.Sum256(given)); got != sum {
		return fmt.Errorf("%s is not the release's module: its SHA-256 is %s", module, got)
	}
	// -interrupt: the made code looks, at every loop and call, whether it
	// was told to end. That is the child's own clock.
	run := exec.Command("go", "run", tool, "-interrupt", "-pkg", "qjs", "-o", made, module)
	run.Stdout, run.Stderr = os.Stdout, os.Stderr
	if err := run.Run(); err != nil {
		return fmt.Errorf("the tool: %w", err)
	}
	source, err := os.ReadFile(made)
	if err != nil {
		return err
	}
	if n := bytes.Count(source, []byte(asMade)); n != 1 {
		return fmt.Errorf("the memory's most was looked for once in %s and found %d times: the tool writes it another way now", made, n)
	}
	return os.WriteFile(made, bytes.Replace(source, []byte(asMade), []byte(held), 1), 0o644)
}
