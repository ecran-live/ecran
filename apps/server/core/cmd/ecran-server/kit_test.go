package main

import (
	"context"
	"errors"
	"fmt"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"

	json "encoding/json/v2"

	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
)

// What somebody is given to have a file plugin written: the text an
// assistant is told (the brief, which the page shows), and the project's
// own plugin, which is the brief's file that works. Both are held here to
// the server as it is: a number the brief says is the server's own number,
// and a file it shows is one the server takes and runs.

// read is a file of the repository as text, its lines ending as they do in
// the repository whichever way a checkout ended them.
func read(t *testing.T, path ...string) string {
	t.Helper()
	text, err := os.ReadFile(filepath.Join(append([]string{"..", "..", "..", "..", ".."}, path...)...))
	if err != nil {
		t.Fatal(err)
	}
	return strings.ReplaceAll(string(text), "\r\n", "\n")
}

func briefText(t *testing.T) string {
	return read(t, "apps", "server", "core", "internal", "web", "brief.md")
}

// blocksOf are the insides of a text's blocks of code.
func blocksOf(text string) []string {
	var blocks []string
	for {
		_, after, found := strings.Cut(text, "\n```")
		if !found {
			return blocks
		}
		_, after, _ = strings.Cut(after, "\n")
		block, rest, closed := strings.Cut(after, "\n```\n")
		if !closed {
			return blocks
		}
		blocks = append(blocks, block+"\n")
		text = "\n" + rest
	}
}

// asked runs a file in a box that is a child of this very program.
func asked(t *testing.T, file string, fetch domain.Fetch) ([]byte, error) {
	t.Helper()
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	return box.New(self, box.DefaultTimes).Rows(context.Background(), file, time.Date(2031, 5, 17, 12, 0, 0, 0, time.UTC), fetch)
}

func noFetch(t *testing.T) domain.Fetch {
	return func(_ context.Context, address string) (domain.Fetched, error) {
		t.Errorf("a file that fetches nothing asked for %q", address)
		return domain.Fetched{}, domain.ErrFetchHostNotApproved
	}
}

// Every number and name the brief gives an assistant is the server's own.
func TestTheBriefSaysWhatTheServerHolds(t *testing.T) {
	brief := strings.Join(strings.Fields(briefText(t)), " ")
	if minute := box.DefaultTimes.Own; minute != time.Minute {
		t.Errorf("the brief says a file has one minute, and it has %v", minute)
	}
	for what, said := range map[string]string{
		"a head's first line":         "exactly `" + domain.ManifestOpens + "`",
		"a head's last line":          "exactly `" + domain.ManifestCloses + "`",
		"a head's size":               fmt.Sprintf("plain ASCII and at most %d KiB", domain.ManifestMost>>10),
		"a plugin's name":             strings.TrimPrefix(domain.ErrNotAPluginName.Error(), "a plugin's name is "),
		"the collection's name":       "Not `" + domain.CollectionName + "`",
		"the hosts of a file":         fmt.Sprintf("at most %d hosts", domain.FileHostsMost),
		"a file's size":               fmt.Sprintf("The whole file is at most %d KiB", domain.FileTextMost>>10),
		"a box's memory":              fmt.Sprintf("%d MiB of memory", domain.BoxMemory>>20),
		"a file's time":               "one minute for a whole ask",
		"a fetched answer's size":     fmt.Sprintf("the answer is at most %d MiB", domain.FetchedMost>>20),
		"a fetch's time":              fmt.Sprintf("one fetch has %d seconds", domain.FetchWait/time.Second),
		"a fetch's time, again":       fmt.Sprintf("within the fetch's %d seconds", domain.FetchWait/time.Second),
		"the fetches of an ask":       fmt.Sprintf("at most %d fetches in one ask", domain.FileFetchesMost),
		"an address's size":           fmt.Sprintf("an address is at most %d KiB", domain.FetchAddressMost>>10),
		"the rows of an answer":       fmt.Sprintf("At most %d rows, each of at most %d titles", domain.MaxRows, domain.MaxRowTitles),
		"an answer's size":            fmt.Sprintf("at most %d MiB as JSON", domain.FileAnswerMost>>20),
		"a row's name":                fmt.Sprintf("at most %d characters", domain.RowNameMost),
		"a row's id":                  "1 to 32 small letters, digits and dashes",
		"an IMDb id":                  "`tt` and 7 to 10 digits",
		"a year":                      "a number from 1870 to 2999",
		"what the answer is asked as": "## What I want",
	} {
		if !strings.Contains(brief, said) {
			t.Errorf("the brief does not say %q (%s)", said, what)
		}
	}
	// What the brief says in numbers of its own, held to what is taken.
	long, tooLong := strings.Repeat("a", 32), strings.Repeat("a", 33)
	if _, ok := domain.ReadRowID(long); !ok {
		t.Error("a row's id of 32 letters is not taken")
	}
	if _, ok := domain.ReadRowID(tooLong); ok {
		t.Error("a row's id of 33 letters is taken")
	}
	for id, taken := range map[string]bool{"tt0000001": true, "tt000001": false, "tt0000000001": true, "tt00000000001": false, "nm0000001": false} {
		if _, err := domain.ReadTitle("movie", id); (err == nil) != taken {
			t.Errorf("the IMDb id %s: taken %v", id, err == nil)
		}
	}
	if !domain.ReadYear(1870) || domain.ReadYear(1869) || !domain.ReadYear(2999) || domain.ReadYear(3000) {
		t.Error("the years that are taken are not the years the brief says")
	}
	// The brief is plain ASCII: it is pasted into whatever an assistant is.
	for _, r := range briefText(t) {
		if r > '~' || (r < ' ' && r != '\n') {
			t.Fatalf("the brief holds %q", r)
		}
	}
}

// The brief's files are files: the first is one the server reads and runs;
// what the second says rows returns is an answer the server takes whole; and
// the file that works is the project's own plugin, to the byte.
func TestTheBriefsFilesAreFiles(t *testing.T) {
	blocks := blocksOf(briefText(t))
	if len(blocks) != 3 {
		t.Fatalf("the brief has %d blocks of code", len(blocks))
	}
	smallest, shape, works := blocks[0], blocks[1], blocks[2]

	manifest, err := plugins.ReadManifest(smallest)
	if err != nil || manifest.Name != "my-list" || !slices.Equal(manifest.Hosts, []string{"lists.example.org"}) {
		t.Fatalf("the brief's smallest file is read as %+v, %v", manifest, err)
	}
	if answer, err := asked(t, smallest, noFetch(t)); err != nil || string(answer) != `{"rows":[]}` {
		t.Errorf("the brief's smallest file answered %s, %v", answer, err)
	}

	answer, err := asked(t, "export function rows() {\n  return "+strings.TrimSpace(shape)+";\n}\n", noFetch(t))
	if err != nil {
		t.Fatalf("what the brief says rows returns is no JavaScript: %v", err)
	}
	rows, left, err := plugins.Files{}.Rows(answer)
	if err != nil || left != nil || len(rows) != 1 || rows[0].ID != "winners" || rows[0].Name != "Festival winners" || len(rows[0].Titles) != 1 ||
		rows[0].Titles[0].IMDb != "tt0000001" || rows[0].Titles[0].Kind != domain.Movie || rows[0].Titles[0].Name != "A film" || rows[0].Titles[0].Year != 1999 {
		t.Errorf("what the brief says rows returns is read as %+v, with %+v left out, %v", rows, left, err)
	}

	if own := read(t, "plugins", "prize-winners", "prize-winners.js"); works != own {
		t.Error("the brief's file that works is not plugins/prize-winners/prize-winners.js: copy the file into the brief again")
	}
}

// The day a file is told is the world's and not the home's, as the brief
// says: a server whose own day is already the next tells the day before.
func TestTheDayAFileIsToldIsTheWorldsAsTheBriefSays(t *testing.T) {
	if brief := briefText(t); !strings.Contains(brief, "by the world's clock (UTC)") {
		t.Error("the brief does not say whose day ask.date is")
	}
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	east := time.Date(2031, 5, 18, 1, 0, 0, 0, time.FixedZone("east", 14*60*60))
	answer, err := box.New(self, box.DefaultTimes).Rows(context.Background(), `export async function rows(ask) { return ask.date }`, east, noFetch(t))
	if err != nil || string(answer) != `"2031-05-17"` {
		t.Errorf("at one in the morning of the 18th, fourteen hours east, a file is told %s, %v", answer, err)
	}
}

// What the brief says a box does not have, it does not have; and what it
// says a file is handed, it is handed.
func TestABoxIsWhatTheBriefSaysItIs(t *testing.T) {
	brief := briefText(t)
	absent := []string{"fetch", "XMLHttpRequest", "console", "setTimeout", "require", "process"}
	for _, name := range absent {
		if !strings.Contains(brief, "no `"+name+"`") && !strings.Contains(brief, "no\n`"+name+"`") {
			t.Errorf("the brief does not say that there is no %s", name)
		}
	}
	file := `export async function rows(ask, host) {
  const there = ["` + strings.Join(absent, `", "`) + `"].filter((name) => typeof globalThis[name] !== "undefined");
  const answer = await host.fetch("https://lists.example.org/list?of=" + encodeURIComponent("a b&c"));
  const list = await answer.json();
  let refused = "it was fetched";
  try {
    await host.fetch("https://elsewhere.example.org/");
  } catch (why) {
    refused = (why instanceof Error) + " " + why.message;
  }
  const said = [ask.date, Object.keys(ask).join(), there.join(), answer.status, answer.ok, typeof (await answer.text()), list.films, refused];
  return { rows: said.map((one, at) => ({ id: "said-" + at, name: String(one) || "nothing", titles: [] })) };
}
`
	var fetched []string
	fetch := func(_ context.Context, address string) (domain.Fetched, error) {
		fetched = append(fetched, address)
		if strings.Contains(address, "elsewhere") {
			return domain.Fetched{}, domain.ErrFetchHostNotApproved
		}
		return domain.Fetched{Status: 203, Body: []byte(`{"films": 7}`)}, nil
	}
	answer, err := asked(t, file, fetch)
	if err != nil {
		var said *domain.FileSaid
		errors.As(err, &said)
		t.Fatalf("%v: %+v", err, said)
	}
	rows, _, err := plugins.Files{}.Rows(answer)
	if err != nil {
		t.Fatalf("%s: %v", answer, err)
	}
	var said []string
	for _, row := range rows {
		said = append(said, row.Name)
	}
	refused, _ := domain.ReadLine("true "+domain.ErrFetchHostNotApproved.Error(), domain.RowNameMost)
	if want := []string{"2031-05-17", "date", "nothing", "203", "true", "string", "7", refused}; !slices.Equal(said, want) {
		t.Errorf("a box said %q", said)
	}
	if want := []string{"https://lists.example.org/list?of=a%20b%26c", "https://elsewhere.example.org/"}; !slices.Equal(fetched, want) {
		t.Errorf("the box asked for %q", fetched)
	}
}

// line is one line of what Wikidata's query service answers the project's
// own plugin: a film of a prize, each member a text, as the service writes
// them. Its films are made up.
func line(prize, film, imdb, year, won, name string) map[string]map[string]string {
	of := map[string]map[string]string{
		"prize": {"type": "uri", "value": "http://www.wikidata.org/entity/" + prize},
		"film":  {"type": "uri", "value": "http://www.wikidata.org/entity/" + film},
		"imdb":  {"type": "literal", "value": imdb},
	}
	number := "http://www.w3.org/2001/XMLSchema#integer"
	if year != "" {
		of["year"] = map[string]string{"type": "literal", "datatype": number, "value": year}
	}
	if won != "" {
		of["won"] = map[string]string{"type": "literal", "datatype": number, "value": won}
	}
	if name != "" {
		of["name"] = map[string]string{"type": "literal", "xml:lang": "mul", "value": name}
	}
	return of
}

func listOf(t *testing.T, lines ...map[string]map[string]string) []byte {
	t.Helper()
	list, err := json.Marshal(map[string]any{
		"head":    map[string]any{"vars": []string{"prize", "film", "imdb", "year", "won", "name"}},
		"results": map[string]any{"bindings": lines},
	})
	if err != nil {
		t.Fatal(err)
	}
	return list
}

const (
	bestPicture, palme, lion = "Q102427", "Q179808", "Q209459"
)

// The project's own plugin is a file the server takes, and of what
// Wikidata's service answers it makes its rows: a row a prize, the newest
// first, a film by its IMDb id.
func TestTheProjectsOwnPluginGivesItsRows(t *testing.T) {
	file := read(t, "plugins", "prize-winners", "prize-winners.js")
	manifest, err := plugins.ReadManifest(file)
	hosts := []string{"query-next.wikidata.org", "query.wikidata.org"}
	if err != nil || manifest.Name != "prize-winners" || !slices.Equal(manifest.Hosts, hosts) {
		t.Fatalf("the project's own plugin is read as %+v, %v", manifest, err)
	}
	if text, err := domain.ReadFileText(file); err != nil || text != file {
		t.Fatalf("the project's own plugin is no text a file is: %v", err)
	}

	lines := []map[string]map[string]string{
		// In no order, as the service gives them.
		line(bestPicture, "Q2", "tt0000002", "2024", "2025", "The film of 2025"),
		line(palme, "Q2", "tt0000002", "2024", "2024", "The film of 2025"),
		line(bestPicture, "Q4", "tt0000004", "1999", "", "A film whose prize has no year"),
		line(bestPicture, "Q1", "tt0000001", "2025", "2026", "The film of 2026"),
		line(bestPicture, "Q5", "tt0000005", "", "", ""),
		// What the query leaves out, were it to come all the same: a
		// person's id, and an id that is none.
		line(bestPicture, "Q6", "nm0000006", "1980", "1981", "A producer"),
		line(bestPicture, "Q7", "tt123", "1980", "1981", "A film with half an id"),
		line(palme, "Q8", "tt0000008", "1850", "1951", "A film with a year that is none"),
	}
	// More winners of one prize than a row takes.
	for n := range 105 {
		lines = append(lines, line(lion, fmt.Sprintf("Q%d", 1000+n), fmt.Sprintf("tt%07d", 1000+n), fmt.Sprint(1900+n), fmt.Sprint(1901+n), fmt.Sprintf("The lion of %d", 1901+n)))
	}
	list := listOf(t, lines...)

	var fetched []string
	answering := func(answers map[string]func() (domain.Fetched, error)) domain.Fetch {
		fetched = nil
		return func(_ context.Context, address string) (domain.Fetched, error) {
			// What the plugin asks for is an address the server would fetch
			// for it: one of the hosts its head names, written as the fetch
			// takes an address.
			if _, err := domain.ReadFetchAddress(address, manifest.Hosts); err != nil {
				t.Errorf("the plugin asked for %q: %v", address, err)
			}
			asked, err := url.Parse(address)
			if err != nil {
				t.Fatal(err)
			}
			if query := asked.Query(); asked.Path != "/sparql" || query.Get("format") != "json" || !strings.Contains(query.Get("query"), "wd:"+bestPicture) ||
				!strings.Contains(query.Get("query"), `STRSTARTS(?id, "tt")`) || !strings.Contains(query.Get("query"), `IN ("en", "mul")`) {
				t.Errorf("the plugin asked %q", address)
			}
			fetched = append(fetched, asked.Host)
			return answers[asked.Host]()
		}
	}
	good := func() (domain.Fetched, error) { return domain.Fetched{Status: 200, Body: list}, nil }
	rowsOf := func(answer []byte) []domain.Row {
		t.Helper()
		rows, left, err := plugins.Files{}.Rows(answer)
		if err != nil || left != nil {
			t.Fatalf("the plugin's answer is read with %+v left out, %v: %.300s", left, err, answer)
		}
		return rows
	}

	// The first host answers: it alone is asked.
	answer, err := asked(t, file, answering(map[string]func() (domain.Fetched, error){hosts[0]: good}))
	if err != nil {
		t.Fatal(err)
	}
	rows := rowsOf(answer)
	if len(rows) != 3 || rows[0].ID != "best-picture" || rows[0].Name != "Best Picture winners" || rows[1].ID != "palme-d-or" || rows[1].Name != "Palme d'Or winners" ||
		rows[2].ID != "golden-lion" || rows[2].Name != "Golden Lion winners" {
		t.Fatalf("the plugin's rows: %+v", rows)
	}
	if !slices.Equal(fetched, hosts[:1]) {
		t.Errorf("the plugin asked %v", fetched)
	}
	var best []string
	for _, title := range rows[0].Titles {
		best = append(best, fmt.Sprintf("%s %s %q %d", title.Kind, title.IMDb, title.Name, title.Year))
	}
	// The newest first, by the year of the prize, or by the film's own where
	// the prize has none; a film with neither last, and with no word that
	// it was not given.
	if want := []string{`movie tt0000001 "The film of 2026" 2025`, `movie tt0000002 "The film of 2025" 2024`,
		`movie tt0000004 "A film whose prize has no year" 1999`, `movie tt0000005 "" 0`}; !slices.Equal(best, want) {
		t.Errorf("the first row's titles: %q", best)
	}
	// A film of two prizes is in both rows; a year that is none is left unsaid.
	if palmes := rows[1].Titles; len(palmes) != 2 || palmes[0].IMDb != "tt0000002" || palmes[1].IMDb != "tt0000008" || palmes[1].Year != 0 {
		t.Errorf("the second row's titles: %+v", palmes)
	}
	// A row is cut at what a row takes, by the file itself: the newest stay.
	if lions := rows[2].Titles; len(lions) != domain.MaxRowTitles || lions[0].Name != "The lion of 2005" || lions[len(lions)-1].Name != "The lion of 1906" {
		t.Errorf("the third row: %d titles, from %q to %q", len(lions), lions[0].Name, lions[len(lions)-1].Name)
	}

	// The first host fails, each way one can: the second is asked.
	for what, first := range map[string]func() (domain.Fetched, error){
		"is too slow":             func() (domain.Fetched, error) { return domain.Fetched{}, domain.ErrFetchSlow },
		"answers 429":             func() (domain.Fetched, error) { return domain.Fetched{Status: 429, Body: []byte("too many")}, nil },
		"answers what is no JSON": func() (domain.Fetched, error) { return domain.Fetched{Status: 200, Body: []byte("<html>")}, nil },
		"answers an empty list":   func() (domain.Fetched, error) { return domain.Fetched{Status: 200, Body: listOf(t)}, nil },
	} {
		answer, err := asked(t, file, answering(map[string]func() (domain.Fetched, error){hosts[0]: first, hosts[1]: good}))
		if err != nil {
			t.Fatalf("the first host %s: %v", what, err)
		}
		if rows := rowsOf(answer); len(rows) != 3 || !slices.Equal(fetched, hosts) {
			t.Errorf("the first host %s: %d rows, asked %v", what, len(rows), fetched)
		}
	}

	// Neither answers: the file fails and says what each said, in the
	// server's own sentence where the fetch was not made. The server then
	// keeps what the file last answered.
	_, err = asked(t, file, answering(map[string]func() (domain.Fetched, error){
		hosts[0]: func() (domain.Fetched, error) { return domain.Fetched{}, domain.ErrFetchSlow },
		hosts[1]: func() (domain.Fetched, error) { return domain.Fetched{Status: 503}, nil },
	}))
	var said *domain.FileSaid
	if !errors.As(err, &said) || !strings.Contains(said.Text, "Wikidata gave no list. query-next.wikidata.org: "+domain.ErrFetchSlow.Error()+"; query.wikidata.org answered 503") {
		t.Errorf("with neither host answering the plugin said: %v", err)
	}
	if !slices.Equal(fetched, hosts) {
		t.Errorf("with neither host answering the plugin asked %v", fetched)
	}
}
