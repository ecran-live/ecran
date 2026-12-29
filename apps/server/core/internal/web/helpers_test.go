package web_test

import (
	"os"
	"path/filepath"
	"testing"
)

// copyOf is a folder with the same records file in it, and no lock held.
func copyOf(t *testing.T, dir string) string {
	t.Helper()
	data, err := os.ReadFile(filepath.Join(dir, "records.json"))
	if err != nil {
		t.Fatal(err)
	}
	to := t.TempDir()
	if err := os.WriteFile(filepath.Join(to, "records.json"), data, 0o600); err != nil {
		t.Fatal(err)
	}
	return to
}
