package records_test

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/domain"
)

var since = time.Date(2030, 1, 1, 12, 0, 0, 0, time.UTC)

func open(t *testing.T, dir string) *records.File {
	t.Helper()
	f, err := records.Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { f.Close() })
	return f
}

// A folder that is not there is a refusal, and the server does not make it:
// a disk that is not mounted must not look like a server nobody owns.
func TestAMissingFolderIsARefusal(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "not-there")
	if _, err := records.Open(dir); !errors.Is(err, records.ErrNoFolder) {
		t.Fatalf("%v", err)
	}
	if _, err := os.Stat(dir); !errors.Is(err, os.ErrNotExist) {
		t.Fatal("the folder was made")
	}
}

func TestAFileWhereTheFolderShouldBeIsARefusal(t *testing.T) {
	name := filepath.Join(t.TempDir(), "a-file")
	os.WriteFile(name, nil, 0o600)
	if _, err := records.Open(name); !errors.Is(err, records.ErrNoFolder) {
		t.Fatalf("%v", err)
	}
}

func TestAnEmptyFolderHasNoOwner(t *testing.T) {
	f := open(t, t.TempDir())
	if _, has := f.Owner(); has {
		t.Fatal("an owner in an empty folder")
	}
}

func TestTheOwnerOutlivesTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if err := f.MakeOwner(domain.Owner{Password: "kept", Since: since}); err != nil {
		t.Fatal(err)
	}
	if err := f.MakeOwner(domain.Owner{Password: "second", Since: since}); !errors.Is(err, domain.ErrOwnerExists) {
		t.Fatalf("a second owner: %v", err)
	}
	f.Close()

	again := open(t, dir)
	owner, has := again.Owner()
	if !has || owner.Password != "kept" || !owner.Since.Equal(since) {
		t.Fatalf("read back: %+v %v", owner, has)
	}
	if err := again.ChangeOwner(domain.Owner{Password: "changed", Since: since}); err != nil {
		t.Fatal(err)
	}
	again.Close()
	owner, _ = open(t, dir).Owner()
	if owner.Password != "changed" {
		t.Fatalf("the change was not kept: %+v", owner)
	}
}

func TestChangeOwnerNeedsAnOwner(t *testing.T) {
	f := open(t, t.TempDir())
	if err := f.ChangeOwner(domain.Owner{Password: "x", Since: since}); !errors.Is(err, domain.ErrNoOwner) {
		t.Fatal(err)
	}
}

// A records file that cannot be taken as one is a refusal, and it is left
// as it is: the server does not start afresh over it.
func TestAnUnreadableFileIsARefusalAndIsLeft(t *testing.T) {
	for name, content := range map[string]string{
		"empty":                                 "",
		"not JSON":                              "these are not records",
		"cut short":                             `{"version": 1, "owner": {"password": "x", "sin`,
		"another version":                       `{"version": 2}`,
		"no version":                            `{}`,
		"an unknown member":                     `{"version": 1, "claimed": false}`,
		"a name twice":                          `{"version": 1, "owner": null, "owner": {"password": "x", "since": "2030-01-01T12:00:00Z"}}`,
		"no password":                           `{"version": 1, "owner": {"password": "", "since": "2030-01-01T12:00:00Z"}}`,
		"too large":                             `{"version": 1, "owner": null}` + strings.Repeat(" ", 5<<20),
		"a key that is none":                    `{"version": 1, "key": {"private": "not base64!", "since": "2030-01-01T12:00:00Z"}}`,
		"an empty key":                          `{"version": 1, "key": {"private": "", "since": "2030-01-01T12:00:00Z"}}`,
		"a device without a secret":             `{"version": 1, "devices": [{"id": "a", "secret": "", "name": "A device", "since": "2030-01-01T12:00:00Z"}]}`,
		"a device with a short secret":          `{"version": 1, "devices": [{"id": "a", "secret": "abcd", "name": "A device", "since": "2030-01-01T12:00:00Z"}]}`,
		"a device without an id":                `{"version": 1, "devices": [{"id": "", "secret": "` + strings.Repeat("ab", 32) + `", "name": "A device", "since": "2030-01-01T12:00:00Z"}]}`,
		"a device without a name":               `{"version": 1, "devices": [{"id": "a", "secret": "` + strings.Repeat("ab", 32) + `", "name": "", "since": "2030-01-01T12:00:00Z"}]}`,
		"a device with a member not known":      `{"version": 1, "devices": [{"id": "a", "secret": "` + strings.Repeat("ab", 32) + `", "name": "A device", "since": "2030-01-01T12:00:00Z", "owner": true}]}`,
		"a plugin of no kind":                   `{"version": 1, "plugins": [{"name": "media", "kinds": [], "since": "2030-01-01T12:00:00Z"}]}`,
		"a plugin of a kind not known":          `{"version": 1, "plugins": [{"name": "media", "kinds": ["everything"], "since": "2030-01-01T12:00:00Z"}]}`,
		"a plugin of one kind twice":            `{"version": 1, "plugins": [{"name": "media", "kinds": ["rows", "rows"], "since": "2030-01-01T12:00:00Z"}]}`,
		"a plugin whose name is not one":        `{"version": 1, "plugins": [{"name": "../keys", "kinds": ["rows"], "since": "2030-01-01T12:00:00Z"}]}`,
		"two plugins of one name":               `{"version": 1, "plugins": [{"name": "media", "kinds": ["rows"], "since": "2030-01-01T12:00:00Z"}, {"name": "media", "kinds": ["skip"], "since": "2030-01-01T12:00:00Z"}]}`,
		"a secret that is none":                 `{"version": 1, "secret": {"value": "not base64!", "since": "2030-01-01T12:00:00Z"}}`,
		"a secret that is short":                `{"version": 1, "secret": {"value": "c2hvcnQ=", "since": "2030-01-01T12:00:00Z"}}`,
		"a typed id that is no id":              `{"version": 1, "matches": [{"folder": "/films", "path": "Film.mkv", "kind": "movie", "imdb": "0063350", "since": "2030-01-01T12:00:00Z"}]}`,
		"a typed id of no kind":                 `{"version": 1, "matches": [{"folder": "/films", "path": "Film.mkv", "kind": "film", "imdb": "tt0063350", "since": "2030-01-01T12:00:00Z"}]}`,
		"a typed id for no file":                `{"version": 1, "matches": [{"folder": "/films", "path": "", "kind": "movie", "imdb": "tt0063350", "since": "2030-01-01T12:00:00Z"}]}`,
		"two typed ids for one file":            `{"version": 1, "matches": [{"folder": "/films", "path": "Film.mkv", "kind": "movie", "imdb": "tt0063350", "since": "2030-01-01T12:00:00Z"}, {"folder": "/films", "path": "Film.mkv", "kind": "movie", "imdb": "tt0100258", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin whose name is none":      `{"version": 1, "files": [{"name": "../keys", "version": "1", "hosts": [], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin of another text":         `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": [], "text": "b", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin without its hash":        `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": [], "text": "a", "hash": "", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin with no text":            `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": [], "text": "", "hash": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin for a host in numbers":   `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": ["127.0.0.1"], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin for five hosts":          `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": ["a.example.org", "b.example.org", "c.example.org", "d.example.org", "e.example.org"], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin with no version":         `{"version": 1, "files": [{"name": "winners", "version": "", "hosts": [], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}]}`,
		"a file plugin with a member not known": `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": [], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z", "trusted": true}]}`,
		"two file plugins of one name":          `{"version": 1, "files": [{"name": "winners", "version": "1", "hosts": [], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}, {"name": "winners", "version": "2", "hosts": [], "text": "a", "hash": "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", "since": "2030-01-01T12:00:00Z"}]}`,
		"two devices with one id":               `{"version": 1, "devices": [` + strings.Repeat(`{"id": "a", "secret": "`+strings.Repeat("ab", 32)+`", "name": "A device", "since": "2030-01-01T12:00:00Z"},`, 1) + `{"id": "a", "secret": "` + strings.Repeat("cd", 32) + `", "name": "Another", "since": "2030-01-01T12:00:00Z"}]}`,
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			file := filepath.Join(dir, "records.json")
			os.WriteFile(file, []byte(content), 0o600)
			if _, err := records.Open(dir); !errors.Is(err, records.ErrUnreadable) {
				t.Fatalf("%v", err)
			}
			left, _ := os.ReadFile(file)
			if string(left) != content {
				t.Fatal("the file was changed")
			}
		})
	}
}

func TestOneServerAFolder(t *testing.T) {
	dir := t.TempDir()
	first := open(t, dir)
	if _, err := records.Open(dir); !errors.Is(err, records.ErrInUse) {
		t.Fatalf("a second server on the folder: %v", err)
	}
	first.Close()
	open(t, dir)
}

// The file is whole at every moment: what a write leaves behind when it
// does not finish is beside the records, never in their place.
func TestTheFileIsWrittenWholeAndPrivate(t *testing.T) {
	dir := t.TempDir()
	leftover := filepath.Join(dir, "records.json.new-123")
	os.WriteFile(leftover, []byte("half a wri"), 0o600)
	f := open(t, dir)
	if _, err := os.Stat(leftover); !errors.Is(err, os.ErrNotExist) {
		t.Fatal("what an unfinished write left was not taken away")
	}
	if err := f.MakeOwner(domain.Owner{Password: "kept", Since: since}); err != nil {
		t.Fatal(err)
	}
	entries, _ := os.ReadDir(dir)
	var names []string
	for _, e := range entries {
		names = append(names, e.Name())
	}
	if strings.Join(names, " ") != "lock records.json" {
		t.Fatalf("the folder holds: %v", names)
	}
	info, _ := os.Stat(filepath.Join(dir, "records.json"))
	if perm := info.Mode().Perm(); perm&0o077 != 0 && os.PathSeparator == '/' {
		t.Fatalf("the records can be read by others: %o", perm)
	}
	data, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !strings.HasSuffix(string(data), "}\n") || !strings.Contains(string(data), `"version": 1`) {
		t.Fatalf("the file: %s", data)
	}
}

// A write that fails changes nothing that is held.
func TestAFailedWriteChangesNothing(t *testing.T) {
	if os.PathSeparator != '/' || os.Geteuid() == 0 {
		t.Skip("needs a folder that can be made read-only")
	}
	dir := t.TempDir()
	f := open(t, dir)
	os.Chmod(dir, 0o500)
	t.Cleanup(func() { os.Chmod(dir, 0o700) })
	if err := f.MakeOwner(domain.Owner{Password: "kept", Since: since}); err == nil {
		t.Fatal("a write into a read-only folder passed")
	}
	if _, has := f.Owner(); has {
		t.Fatal("an owner is held that was not kept")
	}
}

func TestOwnersMadeAtOnceAreOne(t *testing.T) {
	f := open(t, t.TempDir())
	var wg sync.WaitGroup
	var mu sync.Mutex
	made := 0
	for range 16 {
		wg.Go(func() {
			if err := f.MakeOwner(domain.Owner{Password: "kept", Since: since}); err == nil {
				mu.Lock()
				made++
				mu.Unlock()
			}
		})
	}
	wg.Wait()
	if made != 1 {
		t.Fatalf("%d owners were made", made)
	}
}

func device(id, name string) domain.Device {
	d := domain.Device{ID: id, Name: name, Platform: "tvos", Since: since}
	copy(d.Secret[:], strings.Repeat(id, 32))
	return d
}

// The devices and the server's key outlive the server, as the owner does.
func TestTheDevicesAndTheKeyOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if len(f.Devices()) != 0 {
		t.Fatal("an empty folder has devices")
	}
	if _, has := f.ServerKey(); has {
		t.Fatal("an empty folder has a key")
	}
	if err := f.KeepServerKey([]byte("the key, as its maker wrote it"), since); err != nil {
		t.Fatal(err)
	}
	if err := f.KeepServerKey([]byte("another"), since); !errors.Is(err, domain.ErrServerKeyExists) {
		t.Fatalf("a second key: %v", err)
	}
	for _, d := range []domain.Device{device("a", "The first"), device("b", "The second"), device("c", "The third")} {
		if err := f.AddDevice(d); err != nil {
			t.Fatal(err)
		}
	}
	if err := f.AddDevice(device("b", "The second, again")); !errors.Is(err, domain.ErrDeviceExists) {
		t.Fatalf("an id twice: %v", err)
	}
	if err := f.RemoveDevice("b"); err != nil {
		t.Fatal(err)
	}
	if err := f.RemoveDevice("b"); !errors.Is(err, domain.ErrNoSuchDevice) {
		t.Fatalf("taken out twice: %v", err)
	}
	if err := f.DeviceUsed("c", "2030-01-02"); err != nil {
		t.Fatal(err)
	}
	if err := f.DeviceUsed("b", "2030-01-02"); !errors.Is(err, domain.ErrNoSuchDevice) {
		t.Fatalf("a day noted for no device: %v", err)
	}
	f.Close()

	again := open(t, dir)
	key, has := again.ServerKey()
	if !has || string(key) != "the key, as its maker wrote it" {
		t.Fatalf("the key after a start: %q %v", key, has)
	}
	devices := again.Devices()
	if len(devices) != 2 || devices[0] != device("a", "The first") {
		t.Fatalf("the devices after a start: %+v", devices)
	}
	third := device("c", "The third")
	third.Used = "2030-01-02"
	if got, has := again.Device("c"); !has || got != third || devices[1] != third {
		t.Fatalf("the third: %+v", got)
	}
	if _, has := again.Device("b"); has {
		t.Fatal("a device that was taken out is back")
	}
}

func TestTheServerKeepsAtMostSoManyDevices(t *testing.T) {
	f := open(t, t.TempDir())
	for i := range domain.MaxDevices {
		if err := f.AddDevice(device(string(rune('A'+i)), "A device")); err != nil {
			t.Fatal(err)
		}
	}
	if err := f.AddDevice(device("one-more", "One more")); !errors.Is(err, domain.ErrTooManyDevices) {
		t.Fatalf("one more: %v", err)
	}
}

// A day that is the day already noted writes nothing.
func TestTheSameDayIsNotWrittenAgain(t *testing.T) {
	if os.PathSeparator != '/' || os.Geteuid() == 0 {
		t.Skip("needs a folder that can be made read-only")
	}
	dir := t.TempDir()
	f := open(t, dir)
	f.AddDevice(device("a", "A device"))
	if err := f.DeviceUsed("a", "2030-01-02"); err != nil {
		t.Fatal(err)
	}
	os.Chmod(dir, 0o500) // nothing can be written here now
	t.Cleanup(func() { os.Chmod(dir, 0o700) })
	if err := f.DeviceUsed("a", "2030-01-02"); err != nil {
		t.Fatalf("the same day again: %v", err)
	}
	if err := f.DeviceUsed("a", "2030-01-03"); err == nil {
		t.Fatal("another day was noted with nothing written")
	}
}

// A write that fails leaves the devices and the key as they were, in the
// file and in what the server holds.
func TestAFailedWriteChangesNoDevice(t *testing.T) {
	if os.PathSeparator != '/' || os.Geteuid() == 0 {
		t.Skip("needs a folder that can be made read-only")
	}
	dir := t.TempDir()
	f := open(t, dir)
	f.AddDevice(device("a", "The first"))
	os.Chmod(dir, 0o500)
	t.Cleanup(func() { os.Chmod(dir, 0o700) })
	if err := f.AddDevice(device("b", "The second")); err == nil {
		t.Fatal("a device was kept with nothing written")
	}
	if err := f.RemoveDevice("a"); err == nil {
		t.Fatal("a device was taken out with nothing written")
	}
	if err := f.KeepServerKey([]byte("a key"), since); err == nil {
		t.Fatal("a key was kept with nothing written")
	}
	if devices := f.Devices(); len(devices) != 1 || devices[0] != device("a", "The first") {
		t.Fatalf("the devices held: %+v", devices)
	}
	if _, has := f.ServerKey(); has {
		t.Fatal("a key is held that was not kept")
	}
}

func TestThePluginsAndTheSecretOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if len(f.PluginsOn()) != 0 {
		t.Fatal("an empty folder has plugins on")
	}
	if _, has := f.Secret(); has {
		t.Fatal("an empty folder has a secret")
	}
	secret := []byte(strings.Repeat("s", 32))
	if err := f.KeepSecret(secret, since); err != nil {
		t.Fatal(err)
	}
	if err := f.KeepSecret([]byte(strings.Repeat("t", 32)), since); !errors.Is(err, domain.ErrSecretExists) {
		t.Fatalf("a second secret: %v", err)
	}
	media := domain.PluginOn{Name: "media", Kinds: []domain.Kind{domain.KindVersions, domain.KindSkip}, Since: since}
	lists := domain.PluginOn{Name: "lists", Kinds: []domain.Kind{domain.KindRows}, Since: since}
	for _, on := range []domain.PluginOn{media, lists} {
		if err := f.TurnOn(on); err != nil {
			t.Fatal(err)
		}
	}
	media.Kinds = append(media.Kinds, domain.KindStarted)
	if err := f.TurnOn(media); err != nil {
		t.Fatal(err)
	}
	if err := f.TurnOff("lists"); err != nil {
		t.Fatal(err)
	}
	if err := f.TurnOff("lists"); !errors.Is(err, domain.ErrNoSuchPlugin) {
		t.Fatalf("taken out twice: %v", err)
	}
	f.Close()

	again := open(t, dir)
	kept, has := again.Secret()
	if !has || string(kept) != string(secret) {
		t.Fatalf("the secret after a start: %q %v", kept, has)
	}
	on := again.PluginsOn()
	if len(on) != 1 || on[0].Name != "media" || len(on[0].Kinds) != 3 || !on[0].Asks(domain.KindStarted) || on[0].Asks(domain.KindRows) {
		t.Fatalf("the plugins after a start: %+v", on)
	}
}

func TestTheTypedIdsOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if len(f.Matches()) != 0 {
		t.Fatal("an empty folder has typed ids")
	}
	film := domain.Match{Folder: "/films", Path: "Night (1968)/Night (1968).mkv", Title: domain.Title{Kind: domain.Movie, IMDb: "tt0100258"}, Since: since}
	show := domain.Match{Folder: "/series", Path: "Show", Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Since: since}
	for _, m := range []domain.Match{film, show} {
		if err := f.KeepMatch(m); err != nil {
			t.Fatal(err)
		}
	}
	film.IMDb = "tt0063350"
	if err := f.KeepMatch(film); err != nil {
		t.Fatal(err)
	}
	if err := f.ForgetMatch("/series", "Show"); err != nil {
		t.Fatal(err)
	}
	if err := f.ForgetMatch("/series", "Show"); !errors.Is(err, domain.ErrNoSuchMatch) {
		t.Fatalf("forgotten twice: %v", err)
	}
	f.Close()

	again := open(t, dir)
	kept := again.Matches()
	if len(kept) != 1 || kept[0] != film {
		t.Fatalf("the typed ids after a start: %+v", kept)
	}
}

func TestTheServerKeepsAtMostSoManyTypedIds(t *testing.T) {
	// The records with the most, written at once: written one at a time,
	// each is a whole file forced to the disk.
	dir := t.TempDir()
	var all []string
	for i := range domain.MaxMatches {
		all = append(all, fmt.Sprintf(`{"folder": "/films", "path": "Film %d.mkv", "kind": "movie", "imdb": "tt0063350", "since": "2030-01-01T12:00:00Z"}`, i))
	}
	os.WriteFile(filepath.Join(dir, "records.json"), []byte(`{"version": 1, "matches": [`+strings.Join(all, ",")+`]}`), 0o600)
	f := open(t, dir)
	one := domain.Match{Folder: "/films", Path: "One more.mkv", Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}, Since: since}
	if err := f.KeepMatch(one); !errors.Is(err, domain.ErrTooManyMatches) {
		t.Fatalf("%v", err)
	}
	again := domain.Match{Folder: "/films", Path: "Film 0.mkv", Title: domain.Title{Kind: domain.Movie, IMDb: "tt0100258"}, Since: since}
	if err := f.KeepMatch(again); err != nil {
		t.Fatalf("one typed anew at the most: %v", err)
	}

	more := t.TempDir()
	all = append(all, `{"folder": "/films", "path": "One more.mkv", "kind": "movie", "imdb": "tt0063350", "since": "2030-01-01T12:00:00Z"}`)
	os.WriteFile(filepath.Join(more, "records.json"), []byte(`{"version": 1, "matches": [`+strings.Join(all, ",")+`]}`), 0o600)
	if _, err := records.Open(more); !errors.Is(err, records.ErrUnreadable) {
		t.Fatalf("a file of more typed ids than are kept: %v", err)
	}
}

func filePlugin(name, version, text string, hosts ...string) domain.FilePlugin {
	if hosts == nil {
		hosts = []string{}
	}
	return domain.FilePlugin{
		Manifest: domain.Manifest{Name: name, Version: version, Kinds: []domain.Kind{domain.KindRows}, Hosts: hosts},
		Text:     text, Hash: domain.FileHash(text), Since: since,
	}
}

func TestTheFilePluginsOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if len(f.Files()) != 0 {
		t.Fatal("an empty folder has file plugins")
	}
	// A text as a file is: lines, quotes, strokes and a letter from elsewhere.
	text := "// ==ecran-plugin==\n// {}\n// ==/ecran-plugin==\nexport const rows = () => ({ rows: [], said: \"a \\\\ b </script> \u00e9\" });\n"
	winners := filePlugin("winners", "1", text, "lists.example.org", "films.example.com")
	classics := filePlugin("classics", "0.3 b", "export const rows = () => ({ rows: [] });\n")
	for _, file := range []domain.FilePlugin{winners, classics} {
		if err := f.KeepFile(file); err != nil {
			t.Fatal(err)
		}
	}
	// A new text of one that is kept takes its place.
	winners = filePlugin("winners", "2", text+"// more\n", "lists.example.org")
	if err := f.KeepFile(winners); err != nil {
		t.Fatal(err)
	}
	if err := f.ForgetFile("classics"); err != nil {
		t.Fatal(err)
	}
	if err := f.ForgetFile("classics"); !errors.Is(err, domain.ErrNoSuchFilePlugin) {
		t.Fatalf("forgotten twice: %v", err)
	}
	f.Close()

	kept := open(t, dir).Files()
	if len(kept) != 1 || kept[0].Name != "winners" || kept[0].Version != "2" || kept[0].Text != winners.Text || kept[0].Hash != winners.Hash ||
		len(kept[0].Hosts) != 1 || kept[0].Hosts[0] != "lists.example.org" || !kept[0].Since.Equal(since) || len(kept[0].Kinds) != 1 {
		t.Fatalf("the file plugins after a start: %+v", kept)
	}
}

func TestAFilePluginTakenOutIsOutOfWhatAGuestSees(t *testing.T) {
	f := open(t, t.TempDir())
	if err := f.TurnOn(domain.PluginOn{Name: "media", Kinds: []domain.Kind{domain.KindRows}, Since: since}); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"winners", "media"} {
		if err := f.KeepFile(filePlugin(name, "1", "a")); err != nil {
			t.Fatal(err)
		}
	}
	guest := domain.Guest{ID: "a-guest", Name: "A guest", Plugins: []string{"media", "winners"}, Since: since, Until: since.AddDate(0, 0, 7)}
	if err := f.AddGuest(guest); err != nil {
		t.Fatal(err)
	}
	if err := f.ForgetFile("winners"); err != nil {
		t.Fatal(err)
	}
	if kept, _ := f.Guest("a-guest"); len(kept.Plugins) != 1 || kept.Plugins[0] != "media" {
		t.Errorf("after the file was taken out the guest sees %v", kept.Plugins)
	}
	// A file of a service plugin's name is another thing than the plugin: a
	// guest who sees the plugin goes on seeing it.
	if err := f.ForgetFile("media"); err != nil {
		t.Fatal(err)
	}
	if kept, _ := f.Guest("a-guest"); len(kept.Plugins) != 1 || kept.Plugins[0] != "media" {
		t.Errorf("after a file of the plugin's name was taken out the guest sees %v", kept.Plugins)
	}
}

func TestTheServerKeepsAtMostSoManyFilePlugins(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	for i := range domain.FilePluginsMost {
		if err := f.KeepFile(filePlugin(fmt.Sprintf("list-%d", i), "1", "a")); err != nil {
			t.Fatal(err)
		}
	}
	if err := f.KeepFile(filePlugin("one-more", "1", "a")); !errors.Is(err, domain.ErrTooManyFiles) {
		t.Fatalf("one more than are kept: %v", err)
	}
	if err := f.KeepFile(filePlugin("list-0", "2", "b")); err != nil {
		t.Fatalf("a new text of one at the most: %v", err)
	}
	f.Close()
	data, err := os.ReadFile(filepath.Join(dir, "records.json"))
	if err != nil {
		t.Fatal(err)
	}
	more := t.TempDir()
	one := `{"name": "one-more", "version": "1", "hosts": [], "text": "a", "hash": "` + domain.FileHash("a") + `", "since": "2030-01-01T12:00:00Z"}`
	with := strings.Replace(string(data), `"files": [`, `"files": [`+one+`,`, 1)
	if with == string(data) {
		t.Fatal("the records were not written as this test reads them")
	}
	os.WriteFile(filepath.Join(more, "records.json"), []byte(with), 0o600)
	if _, err := records.Open(more); !errors.Is(err, records.ErrUnreadable) {
		t.Fatalf("a file of more file plugins than are kept: %v", err)
	}
}

// Nothing is written that the server would refuse to read at its next start:
// texts that are, written out, larger than the records may be.
func TestRecordsLargerThanAreReadAreNotWritten(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	// A text of quotes is twice its size in the records.
	text := strings.Repeat("\"", domain.FileTextMost)
	kept := 0
	for i := range domain.FilePluginsMost {
		err := f.KeepFile(filePlugin(fmt.Sprintf("list-%d", i), "1", text))
		if errors.Is(err, domain.ErrRecordsFull) {
			break
		}
		if err != nil {
			t.Fatal(err)
		}
		kept++
	}
	if kept == 0 || kept == domain.FilePluginsMost {
		t.Fatalf("%d texts of quotes were kept, and some should have been, and not all", kept)
	}
	if len(f.Files()) != kept {
		t.Errorf("%d file plugins are held after one was refused, and %d were kept", len(f.Files()), kept)
	}
	f.Close()
	// And what was written is read again.
	if again := open(t, dir).Files(); len(again) != kept {
		t.Errorf("%d file plugins after a start, and %d were kept", len(again), kept)
	}
}
