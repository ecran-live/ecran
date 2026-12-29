// make-resource writes the two files Go's linker takes the app's picture,
// its own words and what it asks of Windows from, a processor each:
//
//	go run ./cmd/make-resource       in apps/server/windows
//
// It is run when the brand's numbers or the app's words change. The files
// are kept, and a test holds them equal to what this program writes: nobody
// edits them.
package main

import (
	"fmt"
	"os"
	"path/filepath"

	"ecran.live/server-windows/internal/resource"
)

func main() {
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "packages", "brand", "brand.json"))
	if err != nil {
		fail(err)
	}
	brand, err := resource.ReadBrand(text)
	if err != nil {
		fail(err)
	}
	for _, arch := range []string{"amd64", "arm64"} {
		object, err := resource.Write(brand, arch)
		if err != nil {
			fail(err)
		}
		name := filepath.Join("cmd", "ecran-server-windows", "resource_windows_"+arch+".syso")
		if err := os.WriteFile(name, object, 0o644); err != nil {
			fail(err)
		}
		fmt.Printf("%s, %d bytes\n", name, len(object))
	}
}

func fail(err error) {
	fmt.Fprintln(os.Stderr, "make-resource:", err)
	os.Exit(1)
}
