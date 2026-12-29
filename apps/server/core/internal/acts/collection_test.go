package acts_test

import (
	"context"
	"errors"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strconv"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// A film's first bytes: a Matroska file's head, and then something.
var matroska = append([]byte{0x1A, 0x45, 0xDF, 0xA3, 0x9F, 0x42, 0x86, 0x81, 0x01, 0x42, 0x82, 0x88}, []byte("matroska0123456789abcdef")...)

type collectionBench struct {
	*pluginsBench
	folder     string
	collection *acts.Collection
	plays      *acts.Plays
	playing    *acts.Playing
}

// withCollection is a server with its owner, one folder named, and plugins
// named in this order.
func withCollection(t *testing.T, names ...string) *collectionBench {
	t.Helper()
	b, token := owned(t)
	c := &collectionBench{folder: filepath.Join(t.TempDir(), "Films and series"), playing: b.playing}
	if err := os.MkdirAll(c.folder, 0o755); err != nil {
		t.Fatal(err)
	}
	var named []domain.NamedPlugin
	for _, name := range names {
		named = append(named, domain.NamedPlugin{Name: name, Address: "http://127.0.0.1:7000", Key: "a key long enough to be one, and made up"})
	}
	c.collection = acts.NewCollection(b.owner, acts.FoldersFrom{Variable: []string{c.folder}}, folders.New(), b.records, b.clock, t.Logf)
	secrets := secret.New(b.records, system.Random{}, b.clock)
	if err := secrets.Ready(); err != nil {
		t.Fatal(err)
	}
	c.pluginsBench = &pluginsBench{bench: b, token: token, calls: doubles.NewPluginCalls()}
	c.plugins = acts.NewPlugins(b.owner, named, b.records, c.calls, secrets, b.clock, t.Logf, c.playing, c.collection, b.guests)
	c.plays = acts.NewPlays(c.plugins, b.records, doubles.NoPlays{}, c.playing)
	if err := b.records.AddDevice(television); err != nil {
		t.Fatal(err)
	}
	return c
}

// put makes a file below the folder.
func (c *collectionBench) put(t *testing.T, at string, content []byte) {
	t.Helper()
	name := filepath.Join(c.folder, filepath.FromSlash(at))
	if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(name, content, 0o644); err != nil {
		t.Fatal(err)
	}
}

func (c *collectionBench) versions(t *testing.T, asked domain.Asked) []acts.Placed {
	t.Helper()
	placed, partial, err := c.plugins.Versions(context.Background(), television, "192.0.2.20", asked)
	if err != nil || partial {
		t.Fatalf("%v %v", partial, err)
	}
	return placed
}

func labels(placed []acts.Placed) []string {
	var all []string
	for _, p := range placed {
		all = append(all, p.Label)
	}
	return all
}

var episode = domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Season: 1, Episode: 2}

func TestAFilmAndAnEpisodeAreKnownByTheirNamesAndTheirNFOs(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Films/Night of the Living Dead (1968) [imdbid-tt0063350]/Night of the Living Dead (1968) - 1080p.mkv", matroska)
	c.put(t, "Films/Night (1968)/Night (1968) - 2160p HDR10.mkv", matroska)
	c.put(t, "Films/Night (1968)/movie.nfo", []byte("https://www.imdb.com/title/tt0063350/"))
	c.put(t, "Films/Loose/A Film (1970).mkv", matroska)
	c.put(t, "Films/Loose/A Film (1970).nfo", []byte(`<movie><uniqueid type="imdb">tt0065938</uniqueid></movie>`))
	c.put(t, "Series/Friends (1994)/tvshow.nfo", []byte(`<tvshow><uniqueid type="imdb">tt0108778</uniqueid></tvshow>`))
	c.put(t, "Series/Friends (1994)/Season 01/Friends - S01E02 - The One.mkv", matroska)
	c.put(t, "Series/Friends (1994)/Season 01/Friends - S01E03.mkv", matroska)
	c.put(t, "Films/Unknown (2001)/Unknown (2001).mkv", matroska)
	c.collection.Read()

	if got := labels(c.versions(t, film)); !slices.Equal(got, []string{"Night (1968) - 2160p HDR10", "Night of the Living Dead (1968) - 1080p"}) {
		t.Fatalf("the film: %q", got)
	}
	if got := labels(c.versions(t, domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0065938"}})); !slices.Equal(got, []string{"A Film (1970)"}) {
		t.Fatalf("a film by the NFO of its name: %q", got)
	}
	if got := labels(c.versions(t, episode)); !slices.Equal(got, []string{"Friends - S01E02 - The One"}) {
		t.Fatalf("the episode: %q", got)
	}
	placed := c.versions(t, film)
	if v := placed[0].Offer; v.Height != 2160 || v.HDR != "hdr10" || v.FileName != "Night (1968) - 2160p HDR10.mkv" || v.FileBytes != int64(len(matroska)) {
		t.Fatalf("%+v", v)
	}
	state, err := c.collection.State(c.token)
	if err != nil {
		t.Fatal(err)
	}
	if len(state.Unknown) != 1 || state.Unknown[0].Key != "Films/Unknown (2001)/Unknown (2001).mkv" || state.Unknown[0].Name != "Unknown" || state.Unknown[0].Year != 2001 {
		t.Fatalf("%+v", state.Unknown)
	}
	if f := state.Folders[0]; f.Films != 3 || f.Series != 1 || f.Episodes != 2 || f.At.IsZero() {
		t.Fatalf("%+v", f)
	}
}

// T: a name drawn as markup, a line forged. A file whose path is not text
// is neither drawn nor told.
func TestAFileWhoseNameIsNotTextIsPassedOver(t *testing.T) {
	c := withCollection(t)
	// Windows takes no control character in a file's name.
	notText := 1
	if runtime.GOOS != "windows" {
		c.put(t, "Night (1968) [imdbid-tt0063350]/Night\x1b[2J (1968).mkv", matroska)
		notText++
	}
	c.put(t, "Night (1968) [imdbid-tt0063350]/Night\u202e (1968).mkv", matroska)
	c.put(t, "Night (1968) [imdbid-tt0063350]/Night (1968).mkv", matroska)
	c.collection.Read()
	if got := labels(c.versions(t, film)); !slices.Equal(got, []string{"Night (1968)"}) {
		t.Fatalf("%q", got)
	}
	state, _ := c.collection.State(c.token)
	if state.Folders[0].NotText != notText {
		t.Fatalf("%+v", state.Folders[0])
	}
}

func TestTheCollectionAnswersBeforeThePlugins(t *testing.T) {
	c := withCollection(t, "media")
	c.on(t, "media", domain.KindVersions, domain.KindRows, domain.KindSkip, domain.KindStarted)
	c.calls.Give("media", offer("/a"))
	c.calls.GiveRows("media", domain.Row{ID: "new", Name: "New", Titles: []domain.RowTitle{{Title: film.Title}}})
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", matroska)
	c.collection.Read()

	placed := c.versions(t, film)
	if got := labels(placed); !slices.Equal(got, []string{"Night (1968) [imdbid-tt0063350]", "A version at /a"}) {
		t.Fatalf("%q", got)
	}
	rows, partial, err := c.plugins.Rows(context.Background(), television, "192.0.2.20")
	if err != nil || partial || len(rows) != 2 || rows[0].ID != "collection/new" || rows[1].ID != "media/new" {
		t.Fatalf("%+v %v %v", rows, partial, err)
	}
	// The collection's version is asked of no plugin: skip knows nothing of
	// it, and no plugin is told it began.
	before := len(c.calls.Calls())
	if skip, err := c.plugins.Skip(context.Background(), television, "192.0.2.20", placed[0].Play); err != nil || !reflectEmpty(skip) {
		t.Fatalf("%+v %v", skip, err)
	}
	if err := c.plugins.Started(context.Background(), television, "192.0.2.20", placed[0].Play); err != nil {
		t.Fatal(err)
	}
	if after := len(c.calls.Calls()); after != before {
		t.Fatalf("a plugin was asked of the collection's version: %d calls, %d before", after, before)
	}
}

func reflectEmpty(s domain.Skip) bool {
	return len(s.Parts) == 0 && len(s.Pending) == 0
}

// Where every plugin fails, what the collection holds is still answered:
// the answer says it is partial. With nothing in the collection either, the
// device is told the plugins did not answer.
func TestTheCollectionIsAnsweredWhenThePluginsAreNot(t *testing.T) {
	c := withCollection(t, "media")
	c.on(t, "media", domain.KindVersions, domain.KindRows)
	c.calls.Fail("media", domain.ErrPluginSilent)
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", matroska)
	c.collection.Read()
	placed, partial, err := c.plugins.Versions(context.Background(), television, "192.0.2.20", film)
	if err != nil || !partial || len(placed) != 1 {
		t.Fatalf("%d %v %v", len(placed), partial, err)
	}
	if _, _, err := c.plugins.Versions(context.Background(), television, "192.0.2.20", episode); !errors.Is(err, domain.ErrUnavailable) {
		t.Fatalf("%v", err)
	}
	rows, partial, err := c.plugins.Rows(context.Background(), television, "192.0.2.20")
	if err != nil || !partial || len(rows) != 1 || rows[0].ID != "collection/new" {
		t.Fatalf("%+v %v %v", rows, partial, err)
	}
}

func TestTheRowHoldsEachTitleOnceTheNewestFirst(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968) [imdbid-tt0063350]/Night - 720p.mkv", matroska)
	c.put(t, "Night (1968) [imdbid-tt0063350]/Night - 1080p.mkv", matroska)
	c.put(t, "Friends (1994) [imdb-tt0108778]/Friends - S01E02.mkv", matroska)
	c.put(t, "Friends (1994) [imdb-tt0108778]/Friends - S01E03.mkv", matroska)
	c.put(t, "Unknown (2001).mkv", matroska)
	old := time.Now().Add(-time.Hour)
	for _, at := range []string{"Night (1968) [imdbid-tt0063350]/Night - 720p.mkv", "Night (1968) [imdbid-tt0063350]/Night - 1080p.mkv"} {
		os.Chtimes(filepath.Join(c.folder, filepath.FromSlash(at)), old, old)
	}
	c.collection.Read()
	row, ok := c.collection.Row()
	if !ok || row.ID != domain.CollectionRowID || len(row.Titles) != 2 {
		t.Fatalf("%+v %v", row, ok)
	}
	if row.Titles[0].IMDb != "tt0108778" || row.Titles[0].Kind != domain.Series || row.Titles[0].Name != "Friends" || row.Titles[0].Year != 1994 ||
		row.Titles[1].IMDb != "tt0063350" || row.Titles[1].Name != "Night" || row.Titles[1].Year != 1968 {
		t.Fatalf("%+v", row.Titles)
	}
}

// The owner types an id once for a film's file, or once for a series'
// folder and all its episodes; forgotten, the files are known by their
// names again.
func TestAnIdTypedNamesAFilmOrASeriesAtOnce(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968)/Night (1968).mkv", matroska)
	c.put(t, "Friends (1994)/Season 01/Friends - S01E02.mkv", matroska)
	c.put(t, "Friends (1994)/Season 01/Friends - S01E03.mkv", matroska)
	c.collection.Read()
	state, _ := c.collection.State(c.token)
	if len(state.Unknown) != 2 || state.Unknown[0].Key != "Friends (1994)" || state.Unknown[0].Files != 2 || state.Unknown[0].Kind != domain.Series {
		t.Fatalf("%+v", state.Unknown)
	}
	if err := c.collection.Match(c.token, c.folder, "Friends (1994)", "https://www.imdb.com/title/tt0108778/"); err != nil {
		t.Fatal(err)
	}
	if err := c.collection.Match(c.token, c.folder, "Night (1968)/Night (1968).mkv", "tt0063350"); err != nil {
		t.Fatal(err)
	}
	if len(c.versions(t, film)) != 1 || len(c.versions(t, episode)) != 1 {
		t.Fatal("the typed ids are not known at once")
	}
	if state, _ = c.collection.State(c.token); len(state.Unknown) != 0 || len(state.Matches) != 2 {
		t.Fatalf("%+v", state)
	}
	// Read again, the typed ids stand.
	c.collection.Read()
	if len(c.versions(t, episode)) != 1 {
		t.Fatal("a typed id did not outlive a read")
	}
	if err := c.collection.Forget(c.token, c.folder, "Friends (1994)"); err != nil {
		t.Fatal(err)
	}
	if len(c.versions(t, episode)) != 0 {
		t.Fatal("a forgotten id still names its files")
	}
}

func TestAnIdIsTypedOnlyByTheOwnerForWhatWasFound(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968)/Night (1968).mkv", matroska)
	c.collection.Read()
	for label, try := range map[string]struct {
		token, folder, key, typed string
		err                       error
	}{
		"not signed in":      {"", c.folder, "Night (1968)/Night (1968).mkv", "tt0063350", domain.ErrNotSignedIn},
		"no id":              {c.token, c.folder, "Night (1968)/Night (1968).mkv", "Night of the Living Dead", domain.ErrNotAnID},
		"a file not found":   {c.token, c.folder, "Other (1970).mkv", "tt0063350", domain.ErrNoSuchFile},
		"a folder not named": {c.token, "/elsewhere", "Night (1968)/Night (1968).mkv", "tt0063350", domain.ErrNoSuchFile},
	} {
		if err := c.collection.Match(try.token, try.folder, try.key, try.typed); !errors.Is(err, try.err) {
			t.Errorf("%s: %v", label, err)
		}
	}
	if len(c.records.Matches()) != 0 {
		t.Fatal("an id was kept")
	}
	if _, err := c.collection.State(""); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("the state without the owner: %v", err)
	}
	if err := c.collection.ReadAgain(""); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("a read without the owner: %v", err)
	}
}

// An unplugged drive empties nothing: a folder that cannot be read keeps
// what the last read found, and says why.
func TestAFolderThatCannotBeReadKeepsWhatWasFound(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", matroska)
	c.collection.Read()
	away := c.folder + " away"
	if err := os.Rename(c.folder, away); err != nil {
		t.Fatal(err)
	}
	os.MkdirAll(c.folder, 0o755)
	c.collection.Read()
	if len(c.versions(t, film)) != 1 {
		t.Fatal("an empty folder emptied the collection")
	}
	state, _ := c.collection.State(c.token)
	if !errors.Is(state.Folders[0].Why, domain.ErrFolderUnread) {
		t.Fatalf("%+v", state.Folders[0])
	}
	os.Remove(c.folder)
	os.Rename(away, c.folder)
	os.Remove(filepath.Join(c.folder, "Night (1968) [imdbid-tt0063350].mkv"))
	c.put(t, "Other.mkv", matroska)
	c.collection.Read()
	if len(c.versions(t, film)) != 0 {
		t.Fatal("a file that went is still offered")
	}
	if state, _ := c.collection.State(c.token); state.Folders[0].Why != nil {
		t.Fatalf("a folder read whole still says why it was not: %v", state.Folders[0].Why)
	}
}

func (c *collectionBench) play(t *testing.T, sealed []byte, method, byteRange string) (acts.Played, error) {
	t.Helper()
	return c.plays.Play(context.Background(), sealed, "192.0.2.20", method, byteRange)
}

func TestAFileIsPlayedAsWhatItsFirstBytesSay(t *testing.T) {
	c := withCollection(t)
	body := append(append([]byte{}, matroska...), make([]byte, 1000)...)
	c.put(t, "Night (1968) [imdbid-tt0063350].mp4", body)
	c.collection.Read()
	sealed := c.versions(t, film)[0].Play

	played, err := c.play(t, sealed, "GET", "bytes=4-11")
	if err != nil {
		t.Fatal(err)
	}
	got, _ := io.ReadAll(played.Body)
	played.Done()
	if played.Status != 206 || played.Type != "video/x-matroska" || played.Length != 8 || played.Range != "bytes 4-11/1036" || string(got) != string(body[4:12]) {
		t.Fatalf("%+v %q", played.PlayAnswer, got)
	}
	played, err = c.play(t, sealed, "HEAD", "")
	if err != nil || played.Status != 200 || played.Length != 1036 || played.Body != nil {
		t.Fatalf("%+v %v", played.PlayAnswer, err)
	}
	played.Done()
	played, err = c.play(t, sealed, "GET", "bytes=5000-")
	if err != nil || played.Status != 416 || played.Range != "bytes */1036" || played.Body != nil {
		t.Fatalf("%+v %v", played.PlayAnswer, err)
	}
	played.Done()
}

// T: a playlist, a page or a script dressed as a film is no film, and is not
// sent.
func TestAFileDressedAsAFilmIsNotSent(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", []byte("#EXTM3U\n#EXTINF:10,\nhttp://192.0.2.10/a.ts\n"))
	c.collection.Read()
	sealed := c.versions(t, film)[0].Play
	if _, err := c.play(t, sealed, "GET", ""); !errors.Is(err, domain.ErrUnavailable) {
		t.Fatalf("%v", err)
	}
}

func TestAFileThatWentIsEnded(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", matroska)
	c.collection.Read()
	sealed := c.versions(t, film)[0].Play
	os.Remove(filepath.Join(c.folder, "Night (1968) [imdbid-tt0063350].mkv"))
	if _, err := c.play(t, sealed, "GET", ""); !errors.Is(err, domain.ErrVersionGone) {
		t.Fatalf("before the next read: %v", err)
	}
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", matroska)
	c.put(t, "Other.mkv", matroska)
	os.Remove(filepath.Join(c.folder, "Night (1968) [imdbid-tt0063350].mkv"))
	c.collection.Read()
	if _, err := c.play(t, sealed, "GET", ""); !errors.Is(err, domain.ErrVersionGone) {
		t.Fatalf("after it: %v", err)
	}
}

// A file's play is counted as any play: two a device, and cut at once when
// the device is taken back.
func TestAFilesPlayIsCountedAndCut(t *testing.T) {
	c := withCollection(t)
	for _, name := range []string{"A (2001) [imdbid-tt0000001]", "B (2002) [imdbid-tt0000002]", "C (2003) [imdbid-tt0000003]"} {
		c.put(t, name+".mkv", append(append([]byte{}, matroska...), make([]byte, 1<<20)...))
	}
	c.collection.Read()
	var sealed [][]byte
	for _, id := range []string{"tt0000001", "tt0000002", "tt0000003"} {
		sealed = append(sealed, c.versions(t, domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: id}})[0].Play)
	}
	first, err := c.play(t, sealed[0], "GET", "")
	if err != nil {
		t.Fatal(err)
	}
	second, err := c.play(t, sealed[1], "GET", "")
	if err != nil {
		t.Fatal(err)
	}
	defer second.Done()
	if _, err := c.play(t, sealed[2], "GET", ""); !errors.Is(err, domain.ErrBusy) {
		t.Fatalf("a third: %v", err)
	}
	c.playing.EndDevice(television.ID)
	if _, err := io.ReadAll(first.Body); !errors.Is(err, domain.ErrPlayCut) {
		t.Fatalf("a play of a device taken back went on: %v", err)
	}
	first.Done()
}

// A device that leaves ends its play: the file is read no further. Word of
// it may come a moment after it left.
func TestAFilesPlayEndsWhenItsDeviceLeaves(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", append(append([]byte{}, matroska...), make([]byte, 1<<20)...))
	c.collection.Read()
	ctx, leave := context.WithCancel(context.Background())
	played, err := c.plays.Play(ctx, c.versions(t, film)[0].Play, "192.0.2.20", "GET", "")
	if err != nil {
		t.Fatal(err)
	}
	defer played.Done()
	nothing := make([]byte, 0)
	if _, err := played.Body.Read(nothing); err != nil {
		t.Fatalf("before it left: %v", err)
	}
	leave()
	for deadline := time.Now().Add(5 * time.Second); ; time.Sleep(time.Millisecond) {
		if _, err := played.Body.Read(nothing); errors.Is(err, context.Canceled) {
			return
		}
		if time.Now().After(deadline) {
			t.Fatal("the file is read on for a device that left")
		}
	}
}

func TestNoFolderNamedIsNoCollection(t *testing.T) {
	b, token := owned(t)
	c := acts.NewCollection(b.owner, acts.FoldersFrom{}, folders.New(), b.records, b.clock, t.Logf)
	c.Read()
	if c.Named() || c.Offers(film) != nil {
		t.Fatal("a collection without a folder")
	}
	if _, ok := c.Row(); ok {
		t.Fatal("a row of no folder")
	}
	if state, err := c.State(token); err != nil || state.Named {
		t.Fatalf("%+v %v", state, err)
	}
}

// An id typed for a series' folder names its episodes, and nothing else
// that comes to stand at that path: a film's file of the same name is not
// that series.
func TestATypedIdNamesOnlyWhatItWasTypedFor(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Show.mkv/Season 01/Show - S01E02.mkv", matroska)
	c.collection.Read()
	if err := c.collection.Match(c.token, c.folder, "Show.mkv", "tt0108778"); err != nil {
		t.Fatal(err)
	}
	os.RemoveAll(filepath.Join(c.folder, "Show.mkv"))
	c.put(t, "Show.mkv", matroska)
	c.collection.Read()
	if row, ok := c.collection.Row(); ok {
		t.Fatalf("a film took a series' typed id: %+v", row)
	}
}

func TestTheCollectionAnswersWithinItsBounds(t *testing.T) {
	c := withCollection(t)
	for i := range domain.MaxRowTitles + 1 {
		c.put(t, "Films/Film "+strconv.Itoa(i)+" [imdbid-tt"+strconv.Itoa(1000000+i)+"].mkv", matroska)
	}
	for i := range domain.MaxVersions + 1 {
		c.put(t, "Night (1968) [imdbid-tt0063350]/Night - "+strconv.Itoa(i)+".mkv", matroska)
	}
	c.collection.Read()
	if row, _ := c.collection.Row(); len(row.Titles) != domain.MaxRowTitles {
		t.Fatalf("a row of %d titles", len(row.Titles))
	}
	if offers := c.collection.Offers(film); len(offers) != domain.MaxVersions {
		t.Fatalf("%d versions", len(offers))
	}
}

// A server started again without the folder named ends the references it
// sealed for the collection.
func TestAReferenceOfAFolderNoLongerNamedIsEnded(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night (1968) [imdbid-tt0063350].mkv", matroska)
	c.collection.Read()
	sealed := c.versions(t, film)[0].Play
	unnamed := acts.NewCollection(c.owner, acts.FoldersFrom{}, folders.New(), c.records, c.clock, t.Logf)
	again := acts.NewPlugins(c.owner, nil, c.records, c.calls, secret.New(c.records, system.Random{}, c.clock), c.clock, t.Logf, c.playing, unnamed, c.guests)
	plays := acts.NewPlays(again, c.records, doubles.NoPlays{}, c.playing)
	if _, err := plays.Play(context.Background(), sealed, "192.0.2.20", "GET", ""); !errors.Is(err, domain.ErrReferenceEnded) {
		t.Fatalf("%v", err)
	}
	if _, err := again.Skip(context.Background(), television, "192.0.2.20", sealed); !errors.Is(err, domain.ErrReferenceEnded) {
		t.Fatalf("%v", err)
	}
}
