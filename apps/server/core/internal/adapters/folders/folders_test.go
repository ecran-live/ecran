package folders_test

import (
	"errors"
	"io"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/domain"
)

// write makes a file below a folder, and the folders on its way.
func write(t *testing.T, folder, at, text string) {
	t.Helper()
	name := filepath.Join(folder, filepath.FromSlash(at))
	if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(name, []byte(text), 0o644); err != nil {
		t.Fatal(err)
	}
}

func paths(seen []domain.Seen) []string {
	var all []string
	for _, s := range seen {
		all = append(all, s.Path)
	}
	slices.Sort(all)
	return all
}

func TestAFolderGivesItsVideosAndPassesOverTheRest(t *testing.T) {
	folder := t.TempDir()
	write(t, folder, "Night of the Living Dead (1968)/Night of the Living Dead (1968).mkv", "film")
	write(t, folder, "Night of the Living Dead (1968)/movie.nfo", "https://www.imdb.com/title/tt0063350/")
	write(t, folder, "Night of the Living Dead (1968)/Extras/Interview.mkv", "extra")
	write(t, folder, "Night of the Living Dead (1968)/sample.mkv", "sample")
	write(t, folder, "Show/Season 01/Show - S01E01.mp4", "episode")
	write(t, folder, "Show/.hidden/Show - S01E02.mp4", "hidden")
	write(t, folder, "Show/.Show - S01E03.mp4", "hidden")
	write(t, folder, "@eaDir/thumb.mkv", "a NAS's own")
	write(t, folder, "notes.txt", "text")
	seen, err := folders.New().Walk(folder)
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"Night of the Living Dead (1968)/Night of the Living Dead (1968).mkv", "Show/Season 01/Show - S01E01.mp4"}
	if got := paths(seen); !slices.Equal(got, want) {
		t.Fatalf("%q", got)
	}
	if seen[0].Bytes != 4 || seen[0].Changed.IsZero() {
		t.Fatalf("%+v", seen[0])
	}
}

// T: a path that leaves the folder. A link is not followed into, and a
// file is opened through the folder alone: a link out, a "..", an absolute
// path open nothing.
func TestALinkIsNeitherWalkedNorAWayOut(t *testing.T) {
	base := t.TempDir()
	folder, outside := filepath.Join(base, "folder"), filepath.Join(base, "outside")
	write(t, folder, "Film (1968)/Film (1968).mkv", "film")
	write(t, outside, "secret.mkv", "outside")
	write(t, outside, "Other (1970)/Other (1970).mkv", "outside")
	for link, target := range map[string]string{
		"link-out.mkv":       filepath.Join(outside, "secret.mkv"),
		"folder-out":         outside,
		"link-in.mkv":        "Film (1968)/Film (1968).mkv",
		"Film (1968)/up.mkv": "../../outside/secret.mkv",
	} {
		if err := os.Symlink(target, filepath.Join(folder, filepath.FromSlash(link))); err != nil {
			t.Skipf("no links here: %v", err)
		}
	}
	seen, err := folders.New().Walk(folder)
	if err != nil {
		t.Fatal(err)
	}
	if got := paths(seen); !slices.Equal(got, []string{"Film (1968)/Film (1968).mkv"}) {
		t.Fatalf("%q", got)
	}
	for _, out := range []string{
		"link-out.mkv", "folder-out/secret.mkv", "folder-out/Other (1970)/Other (1970).mkv", "Film (1968)/up.mkv",
		"../outside/secret.mkv", "Film (1968)/../../outside/secret.mkv", filepath.Join(outside, "secret.mkv"),
	} {
		if file, err := folders.New().Open(folder, out); !errors.Is(err, domain.ErrNoSuchFile) {
			if file != nil {
				file.Close()
			}
			t.Errorf("%q was opened: %v", out, err)
		}
		if _, err := folders.New().Small(folder, out, 100); !errors.Is(err, domain.ErrNoSuchFile) {
			t.Errorf("%q was read: %v", out, err)
		}
	}
}

func TestAFileIsOpenedToPlay(t *testing.T) {
	folder := t.TempDir()
	write(t, folder, "Film (1968)/Film (1968).mkv", "0123456789")
	file, err := folders.New().Open(folder, "Film (1968)/Film (1968).mkv")
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()
	part := make([]byte, 4)
	if n, err := file.ReadAt(part, 3); err != nil || n != 4 || string(part) != "3456" || file.Size() != 10 {
		t.Fatalf("%d %v %q %d", n, err, part, file.Size())
	}
	for _, none := range []string{"Film (1968)", "nothing.mkv", ""} {
		if _, err := folders.New().Open(folder, none); !errors.Is(err, domain.ErrNoSuchFile) {
			t.Errorf("%q: %v", none, err)
		}
	}
}

func TestASmallFileIsReadWholeOrNotAtAll(t *testing.T) {
	folder := t.TempDir()
	write(t, folder, "Film/movie.nfo", strings.Repeat("x", 100))
	if data, err := folders.New().Small(folder, "Film/movie.nfo", 100); err != nil || len(data) != 100 {
		t.Fatalf("%d %v", len(data), err)
	}
	if _, err := folders.New().Small(folder, "Film/movie.nfo", 99); !errors.Is(err, domain.ErrNoSuchFile) {
		t.Fatalf("a file larger than is read: %v", err)
	}
	if _, err := folders.New().Small(folder, "Film", 100); !errors.Is(err, domain.ErrNoSuchFile) {
		t.Fatalf("a folder: %v", err)
	}
}

// An unplugged drive leaves an empty folder, or none: that is a folder that
// could not be read, never one whose files all went.
func TestAFolderThatIsNotThereOrEmptyIsUnread(t *testing.T) {
	for label, folder := range map[string]string{
		"not there": filepath.Join(t.TempDir(), "unplugged"),
		"empty":     t.TempDir(),
	} {
		if _, err := folders.New().Walk(folder); !errors.Is(err, domain.ErrFolderUnread) {
			t.Errorf("%s: %v", label, err)
		}
	}
}

// T: a tree without end. A folder is read to the bounds and no further, and
// says that it was cut.
func TestAFolderIsReadToItsBounds(t *testing.T) {
	folder := t.TempDir()
	deep := "a/b/c/d/e"
	write(t, folder, "Film (1968).mkv", "film")
	write(t, folder, deep+"/Deep (1970).mkv", "deep")
	seen, err := folders.Within(10, 100, 4).Walk(folder)
	if !errors.Is(err, domain.ErrFolderCut) || !slices.Equal(paths(seen), []string{"Film (1968).mkv"}) {
		t.Fatalf("too deep: %q %v", paths(seen), err)
	}
	for i := range 5 {
		write(t, folder, "Many/Film "+strings.Repeat("x", i+1)+" (2000).mkv", "film")
	}
	seen, err = folders.Within(3, 100, 16).Walk(folder)
	if !errors.Is(err, domain.ErrFolderCut) || len(seen) != 3 {
		t.Fatalf("too many files: %d %v", len(seen), err)
	}
	seen, err = folders.Within(100, 4, 16).Walk(folder)
	if !errors.Is(err, domain.ErrFolderCut) || len(seen) > 4 {
		t.Fatalf("too many entries: %d %v", len(seen), err)
	}
	seen, err = folders.Within(100, 100, 16).Walk(folder)
	if err != nil || len(seen) != 7 {
		t.Fatalf("within its bounds: %d %v", len(seen), err)
	}
}

func TestAFileIsReadWhereItSays(t *testing.T) {
	folder := t.TempDir()
	write(t, folder, "a.mkv", "abc")
	file, err := folders.New().Open(folder, "a.mkv")
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()
	all, err := io.ReadAll(io.NewSectionReader(file, 0, file.Size()))
	if err != nil || string(all) != "abc" {
		t.Fatalf("%q %v", all, err)
	}
}
