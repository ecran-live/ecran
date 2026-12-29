package records_test

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/domain"
)

func TestTheFoldersAndTheNameOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if _, named := f.ServerName(); named || len(f.Folders()) != 0 {
		t.Fatal("an empty folder has a name or folders")
	}
	films, series := filepath.Join(dir, "Films"), filepath.Join(dir, "Series")
	for _, folder := range []string{films, series} {
		if err := f.KeepFolder(domain.NamedFolder{Folder: folder, Since: since}); err != nil {
			t.Fatal(err)
		}
	}
	if err := f.KeepFolder(domain.NamedFolder{Folder: films, Since: since}); !errors.Is(err, domain.ErrFolderNamed) {
		t.Fatalf("named twice: %v", err)
	}
	if err := f.ForgetFolder(films); err != nil {
		t.Fatal(err)
	}
	if err := f.ForgetFolder(films); !errors.Is(err, domain.ErrNoSuchFolder) {
		t.Fatalf("forgotten twice: %v", err)
	}
	for _, name := range []string{"Ecran upstairs", "Ecran downstairs"} {
		if err := f.KeepServerName(name, since); err != nil {
			t.Fatal(err)
		}
	}
	f.Close()

	again := open(t, dir)
	kept := again.Folders()
	if len(kept) != 1 || kept[0] != (domain.NamedFolder{Folder: series, Since: since}) {
		t.Fatalf("the folders after a start: %+v", kept)
	}
	if name, named := again.ServerName(); !named || name != "Ecran downstairs" {
		t.Fatalf("the name after a start: %q", name)
	}
}

func TestTheServerKeepsAtMostSoManyFolders(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	for i := range domain.MaxCollectionFolders {
		if err := f.KeepFolder(domain.NamedFolder{Folder: filepath.Join(dir, fmt.Sprint("Folder ", i)), Since: since}); err != nil {
			t.Fatal(i, err)
		}
	}
	if err := f.KeepFolder(domain.NamedFolder{Folder: filepath.Join(dir, "One more"), Since: since}); !errors.Is(err, domain.ErrTooManyFolders) {
		t.Fatalf("one more: %v", err)
	}
	if len(f.Folders()) != domain.MaxCollectionFolders {
		t.Fatalf("%d folders", len(f.Folders()))
	}
}

// What is kept of a folder or a name is read as strictly as it is taken at
// the page: a records file written by another hand does not get a path that
// is none, or a name that is not drawn, past the page's own bounds.
func TestFoldersAndANameThatAreNoneAreARefusal(t *testing.T) {
	dir := t.TempDir()
	quoted := func(text string) string {
		written, err := json.Marshal(text)
		if err != nil {
			t.Fatal(err)
		}
		return string(written)
	}
	folder := func(path string) string {
		return `{"folder": ` + quoted(path) + `, "since": "2030-01-01T12:00:00Z"}`
	}
	films := filepath.Join(dir, "Films")
	var many []string
	for i := range domain.MaxCollectionFolders + 1 {
		many = append(many, folder(filepath.Join(dir, fmt.Sprint("Folder ", i))))
	}
	for name, content := range map[string]string{
		"a folder that is no whole path":     `{"version": 1, "folders": [` + folder("Films") + `]}`,
		"a folder with no path":              `{"version": 1, "folders": [` + folder("") + `]}`,
		"a folder that is not plain":         `{"version": 1, "folders": [` + folder(films+string(filepath.Separator)+".."+string(filepath.Separator)+"Films") + `]}`,
		"a folder of two lines":              `{"version": 1, "folders": [` + folder(films+"\nFilms") + `]}`,
		"a folder with a member not known":   `{"version": 1, "folders": [{"folder": ` + quoted(films) + `, "since": "2030-01-01T12:00:00Z", "write": true}]}`,
		"one folder twice":                   `{"version": 1, "folders": [` + folder(films) + `, ` + folder(films) + `]}`,
		"more folders than the server takes": `{"version": 1, "folders": [` + strings.Join(many, ", ") + `]}`,
		"a name of nothing":                  `{"version": 1, "name": {"name": "", "since": "2030-01-01T12:00:00Z"}}`,
		"a name of two lines":                `{"version": 1, "name": {"name": "Ecran\nupstairs", "since": "2030-01-01T12:00:00Z"}}`,
		"a name with a space before it":      `{"version": 1, "name": {"name": " Ecran", "since": "2030-01-01T12:00:00Z"}}`,
		"a name too long":                    `{"version": 1, "name": {"name": "` + strings.Repeat("n", domain.ServerNameMostBytes+1) + `", "since": "2030-01-01T12:00:00Z"}}`,
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			file := filepath.Join(dir, "records.json")
			os.WriteFile(file, []byte(content), 0o600)
			if _, err := records.Open(dir); !errors.Is(err, records.ErrUnreadable) {
				t.Fatalf("%v", err)
			}
		})
	}
	// The same shapes, sound, are read.
	sound := `{"version": 1, "folders": [` + folder(films) + `], "name": {"name": "Ecran upstairs", "since": "2030-01-01T12:00:00Z"}}`
	os.WriteFile(filepath.Join(dir, "records.json"), []byte(sound), 0o600)
	f, err := records.Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	f.Close()
}
