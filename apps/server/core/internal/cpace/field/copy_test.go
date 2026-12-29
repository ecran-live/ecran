package field

import (
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

// The two copied files are Go's own, but for their imports. A Go that
// changes its arithmetic changes it here too, or this test says so.
func TestTheCopyIsGosOwn(t *testing.T) {
	from := filepath.Join(runtime.GOROOT(), "src", "crypto", "internal", "fips140", "edwards25519", "field")
	if _, err := os.Stat(from); err != nil {
		t.Skipf("this Go came without its source: %v", err)
	}
	asHere := strings.NewReplacer(
		"\t_ \"crypto/internal/fips140/check\"\n", "",
		`"crypto/internal/fips140/subtle"`, `"crypto/subtle"`,
		`"crypto/internal/fips140deps/byteorder"`, `"encoding/binary"`,
		"byteorder.LEUint64(", "binary.LittleEndian.Uint64(",
		"byteorder.LEPutUint64(", "binary.LittleEndian.PutUint64(",
	)
	for _, name := range []string{"fe.go", "fe_generic.go"} {
		theirs, err := os.ReadFile(filepath.Join(from, name))
		if err != nil {
			t.Fatal(err)
		}
		ours, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		// A checkout may end the lines its own system's way; Go's source
		// ends them one way everywhere. The lines are compared, not
		// their ends.
		lines := func(text []byte) string { return strings.ReplaceAll(string(text), "\r\n", "\n") }
		if asHere.Replace(lines(theirs)) != lines(ours) {
			t.Errorf("%s is no longer Go's own: copy it anew (README.md)", name)
		}
		if strings.Contains(string(ours), "crypto/internal") {
			t.Errorf("%s still names a package Go keeps to itself", name)
		}
	}
}
