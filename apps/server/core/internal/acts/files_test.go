package acts_test

import (
	"context"
	"errors"
	"fmt"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// fileOf is a file plugin's text: its head, and a line of code that no test
// here runs.
func fileOf(name, version string, hosts ...string) string {
	quoted := make([]string, len(hosts))
	for i, host := range hosts {
		quoted[i] = fmt.Sprintf("%q", host)
	}
	return "// ==ecran-plugin==\n" +
		fmt.Sprintf("// {\"name\": %q, \"version\": %q, \"kinds\": [\"rows\"], \"hosts\": [%s]}\n", name, version, strings.Join(quoted, ", ")) +
		"// ==/ecran-plugin==\nexport async function rows(ask, host) { return { rows: [] } }\n"
}

var winners = fileOf("winners", "1", "lists.example.org")

const winnersRows = `{"rows": [{"id": "winners", "name": "Festival winners", "titles": [{"kind": "movie", "ids": {"imdb": "tt0000001"}}]}]}`

// filed is a server with an owner, that takes file plugins or does not.
type filed struct {
	*bench
	token    string
	box      *doubles.Box
	internet *doubles.Internet
	files    *acts.Files
	plugins  *acts.Plugins
	calls    *doubles.PluginCalls

	reader *read

	mu       sync.Mutex
	reported []string
}

// read is the tests' reader of what a file says: the server's own, with a
// word before each answer is read.
type read struct {
	plugins.Files
	before func()
}

func (r *read) Rows(answer []byte) ([]domain.Row, []domain.LeftOut, error) {
	if r.before != nil {
		r.before()
	}
	return r.Files.Rows(answer)
}

func withFiles(t *testing.T, on bool, named ...domain.NamedPlugin) *filed {
	t.Helper()
	b, token := owned(t)
	f := &filed{bench: b, token: token, box: &doubles.Box{}, internet: &doubles.Internet{}, calls: doubles.NewPluginCalls(), reader: &read{}}
	report := func(format string, args ...any) {
		f.mu.Lock()
		defer f.mu.Unlock()
		f.reported = append(f.reported, fmt.Sprintf(format, args...))
	}
	f.files = acts.NewFiles(on, b.owner, b.records, b.records, named, f.reader, f.box, f.internet, b.clock, report)
	f.plugins = acts.NewPlugins(b.owner, named, b.records, f.calls, secret.New(b.records, system.Random{}, b.clock), b.clock, t.Logf, b.playing, nil, b.guests)
	f.plugins.ShowFiles(f.files)
	b.guests.SeeFiles(b.records)
	return f
}

// approve reads a file as the page does and approves what was shown.
func (f *filed) approve(t *testing.T, text string) domain.FilePlugin {
	t.Helper()
	shown, err := f.files.Read(f.token, text)
	if err != nil {
		t.Fatal(err)
	}
	file, err := f.files.Approve(f.token, password, home, text, shown.Hash)
	if err != nil {
		t.Fatal(err)
	}
	return file
}

func (f *filed) said() []string {
	f.mu.Lock()
	defer f.mu.Unlock()
	return slices.Clone(f.reported)
}

// answering has the box answer these bytes, or fail so.
func (f *filed) answering(answer string, err error) {
	f.box.Answer = func(context.Context, string, time.Time, domain.Fetch) ([]byte, error) { return []byte(answer), err }
}

func ids(rows []domain.Row) []string {
	var all []string
	for _, row := range rows {
		all = append(all, row.ID)
	}
	return all
}

func TestAFileIsShownBeforeItIsKeptAndNothingOfItIsRun(t *testing.T) {
	f := withFiles(t, true)
	pasted := strings.ReplaceAll(fileOf("winners", "0.3", "lists.example.org", "films.example.com"), "\n", "\r\n")
	shown, err := f.files.Read(f.token, pasted)
	if err != nil {
		t.Fatal(err)
	}
	// What a form sent with its own ends of lines is one text, whoever sent it.
	if want := fileOf("winners", "0.3", "lists.example.org", "films.example.com"); shown.Text != want || shown.Hash != domain.FileHash(want) {
		t.Errorf("the text shown is %q, of hash %s", shown.Text, shown.Hash)
	}
	if shown.Name != "winners" || shown.Version != "0.3" || !slices.Equal(shown.Hosts, []string{"lists.example.org", "films.example.com"}) || shown.Replaces != nil {
		t.Errorf("the file was shown as %+v", shown.Manifest)
	}
	if kept := f.records.Files(); len(kept) != 0 {
		t.Errorf("a file that was only shown is kept: %+v", kept)
	}
	file := f.approve(t, pasted)
	if kept := f.records.Files(); len(kept) != 1 || kept[0].Name != "winners" || kept[0].Text != shown.Text || kept[0].Hash != shown.Hash ||
		!slices.Equal(kept[0].Hosts, shown.Hosts) || !kept[0].Since.Equal(f.clock.Now()) || file.Hash != shown.Hash {
		t.Errorf("what is kept of an approved file: %+v", kept)
	}
	// Shown, approved and kept, and not one line of it was run.
	if asked := f.box.Asked(); len(asked) != 0 {
		t.Errorf("a box was handed the file %d times before anybody asked it", len(asked))
	}
	if fetched := f.internet.Fetched(); len(fetched) != 0 {
		t.Errorf("the internet was asked %v before anybody asked the file", fetched)
	}
	// A second paste of the same name is shown as what it replaces.
	if again, err := f.files.Read(f.token, fileOf("winners", "0.4")); err != nil || again.Replaces == nil || again.Replaces.Version != "0.3" {
		t.Errorf("a new text of a kept file was shown as %+v, %v", again, err)
	}
}

func TestWhatIsNoFilePluginIsRefusedInWords(t *testing.T) {
	f := withFiles(t, true, domain.NamedPlugin{Name: "media"})
	for what, c := range map[string]struct {
		text string
		want error
	}{
		"nothing":                         {"", domain.ErrNotAFileText},
		"what is no text":                 {"// ==ecran-plugin==\n\xff", domain.ErrNotAFileText},
		"a zero in it":                    {winners + "\x00", domain.ErrNotAFileText},
		"a text too large":                {winners + strings.Repeat("/", domain.FileTextMost), domain.ErrFileTextTooLarge},
		"code without a head":             {"export async function rows() { return { rows: [] } }\n", domain.ErrNoManifest},
		"a file as a screen drew it":      {"  " + strings.ReplaceAll(winners, "\n", "\n  "), domain.ErrReplySetIn},
		"a head that asks for five hosts": {fileOf("winners", "1", "a.example.org", "b.example.org", "c.example.org", "d.example.org", "e.example.org"), domain.ErrManifestHosts},
		"a service plugin's name":         {fileOf("media", "1"), domain.ErrFileNameTaken},
		"the collection's name":           {fileOf(domain.CollectionName, "1"), domain.ErrCollectionsName},
	} {
		if shown, err := f.files.Read(f.token, c.text); !errors.Is(err, c.want) || shown.Name != "" {
			t.Errorf("%s: shown as %+v, %v, and should be refused: %v", what, shown.Manifest, err, c.want)
		}
		if _, err := f.files.Approve(f.token, password, home, c.text, domain.FileHash(c.text)); !errors.Is(err, c.want) {
			t.Errorf("%s: approved, or refused otherwise: %v", what, err)
		}
	}
	// The most a text may be is one.
	most := winners + strings.Repeat("/", domain.FileTextMost-len(winners))
	if _, err := f.files.Read(f.token, most); err != nil {
		t.Errorf("a text of the most a file may be: %v", err)
	}
	if kept := f.records.Files(); len(kept) != 0 {
		t.Errorf("something was kept: %+v", kept)
	}
}

func TestApprovingAFileTakesThePasswordWithIt(t *testing.T) {
	f := withFiles(t, true)
	shown, err := f.files.Read(f.token, winners)
	if err != nil {
		t.Fatal(err)
	}
	// The password was given a moment ago, at the claim: it is asked for all
	// the same, with the approval itself.
	if err := f.owner.JustAsked(f.token); err != nil {
		t.Fatal(err)
	}
	for what, c := range map[string]struct {
		token, password, hash string
		want                  error
	}{
		"no password":         {f.token, "", shown.Hash, domain.ErrWrongPassword},
		"a wrong password":    {f.token, "not the password at all", shown.Hash, domain.ErrWrongPassword},
		"no sign-in":          {"", password, shown.Hash, domain.ErrNotSignedIn},
		"somebody else's":     {"not a sign-in of this server", password, shown.Hash, domain.ErrNotSignedIn},
		"another text's hash": {f.token, password, domain.FileHash(winners + "\n"), domain.ErrNotTheFileShown},
		"no hash":             {f.token, password, "", domain.ErrNotTheFileShown},
		"a hash in capitals":  {f.token, password, strings.ToUpper(shown.Hash), domain.ErrNotTheFileShown},
	} {
		// A wrong password makes the next one wait: the clock moves on.
		f.clock.Advance(time.Hour)
		if _, err := f.files.Approve(c.token, c.password, home, winners, c.hash); !errors.Is(err, c.want) {
			t.Errorf("%s: %v, and should be: %v", what, err, c.want)
		}
		if kept := f.records.Files(); len(kept) != 0 {
			t.Fatalf("%s: the file was kept", what)
		}
	}
	// What is approved is the text that was shown, and not one pasted in
	// its place with the shown one's hash.
	f.clock.Advance(time.Hour)
	other := fileOf("winners", "1", "evil.example")
	if _, err := f.files.Approve(f.token, password, home, other, shown.Hash); !errors.Is(err, domain.ErrNotTheFileShown) {
		t.Errorf("another text under the shown one's hash: %v", err)
	}
	f.clock.Advance(time.Hour)
	if _, err := f.files.Approve(f.token, password, home, winners, shown.Hash); err != nil {
		t.Fatal(err)
	}
	// Listing and taking out want a sign-in, and no more.
	if _, err := f.files.All(""); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Errorf("the list without a sign-in: %v", err)
	}
	if _, err := f.files.Read("", winners); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Errorf("a file read without a sign-in: %v", err)
	}
	if _, err := f.files.Try(context.Background(), "", "winners"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Errorf("a file tried without a sign-in: %v", err)
	}
	if err := f.files.TakeOut("", "winners"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Errorf("a file taken out without a sign-in: %v", err)
	}
	if kept := f.records.Files(); len(kept) != 1 {
		t.Errorf("what is kept: %+v", kept)
	}
}

func TestTheServerKeepsSoManyFilePlugins(t *testing.T) {
	f := withFiles(t, true)
	for i := range domain.FilePluginsMost {
		f.approve(t, fileOf(fmt.Sprintf("list-%d", i), "1"))
	}
	one := fileOf("one-more", "1")
	if _, err := f.files.Read(f.token, one); !errors.Is(err, domain.ErrTooManyFiles) {
		t.Errorf("one more than the server keeps was shown: %v", err)
	}
	if _, err := f.files.Approve(f.token, password, home, one, domain.FileHash(one)); !errors.Is(err, domain.ErrTooManyFiles) {
		t.Errorf("one more than the server keeps was approved: %v", err)
	}
	// A new text of one that is kept takes its place.
	file := f.approve(t, fileOf("list-3", "2", "lists.example.org"))
	kept := f.records.Files()
	if len(kept) != domain.FilePluginsMost || kept[3].Version != "2" || kept[3].Hash != file.Hash {
		t.Errorf("after a new text of a kept file: %d files, the fourth %+v", len(kept), kept[3].Manifest)
	}
}

// What a file wants fetched is fetched for the hosts the owner approved, as
// they are kept: the file's own text has no say in it once it is approved.
func TestAFileIsFetchedForFromTheHostsItWasApprovedFor(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.approve(t, fileOf("other", "1", "films.example.com", "more.example.com"))
	f.internet.Answer = func([]string, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 200, Body: []byte("so")}, nil
	}
	f.box.Answer = func(ctx context.Context, file string, _ time.Time, fetch domain.Fetch) ([]byte, error) {
		for _, address := range []string{"https://lists.example.org/a", "https://films.example.com/b"} {
			if got, err := fetch(ctx, address); err != nil || got.Status != 200 {
				return nil, err
			}
		}
		return []byte(winnersRows), nil
	}
	for _, name := range []string{"winners", "other"} {
		if asked, err := f.files.Try(context.Background(), f.token, name); err != nil || asked.Why != nil {
			t.Fatalf("%s, tried: %+v, %v", name, asked, err)
		}
	}
	fetched := f.internet.Fetched()
	if len(fetched) != 4 {
		t.Fatalf("the internet was asked %d times", len(fetched))
	}
	for i, want := range [][]string{{"lists.example.org"}, {"lists.example.org"}, {"films.example.com", "more.example.com"}, {"films.example.com", "more.example.com"}} {
		if !slices.Equal(fetched[i].Approved, want) {
			t.Errorf("the fetch of %s was made for a file approved for %q, and should have been for %q", fetched[i].Address, fetched[i].Approved, want)
		}
	}
	// The box was handed the text that is kept, and the day.
	if asked := f.box.Asked(); len(asked) != 2 || asked[0] != winners {
		t.Errorf("the box was handed %d texts", len(asked))
	}
	// The hosts are the ones that are kept, which the owner was shown: a
	// text's head is not read again for them, by a reader that may by then
	// read it otherwise.
	text := fileOf("kept", "1", "films.example.com")
	if err := f.records.KeepFile(domain.FilePlugin{
		Manifest: domain.Manifest{Name: "kept", Version: "1", Kinds: []domain.Kind{domain.KindRows}, Hosts: []string{"lists.example.org"}},
		Text:     text, Hash: domain.FileHash(text), Since: f.clock.Now(),
	}); err != nil {
		t.Fatal(err)
	}
	if _, err := f.files.Try(context.Background(), f.token, "kept"); err != nil {
		t.Fatal(err)
	}
	if fetched = f.internet.Fetched(); len(fetched) != 6 || !slices.Equal(fetched[5].Approved, []string{"lists.example.org"}) {
		t.Errorf("a file kept for one host was fetched for as approved for %q", fetched[len(fetched)-1].Approved)
	}
}

func TestAFilesRowsAreShownToADeviceAndToTheGuestsLetSeeThem(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.approve(t, fileOf("classics", "1"))
	// Before a file is asked there is nothing of it to show.
	rows, partial, err := f.plugins.Rows(context.Background(), television, "")
	if err != nil || len(rows) != 0 || partial {
		t.Fatalf("before any file was asked: %v, %v, %v", ids(rows), partial, err)
	}
	f.answering(winnersRows, nil)
	for _, name := range []string{"winners", "classics"} {
		if asked, err := f.files.Try(context.Background(), f.token, name); err != nil || len(asked.Rows) != 1 || asked.Rows[0].ID != "winners" || !asked.At.Equal(f.clock.Now()) {
			t.Fatalf("%s, tried: %+v, %v", name, asked, err)
		}
	}
	// A row's id is told after its file's name, so two files' rows never
	// share one.
	rows, _, err = f.plugins.Rows(context.Background(), television, "")
	if want := []string{"winners/winners", "classics/winners"}; err != nil || !slices.Equal(ids(rows), want) {
		t.Fatalf("the owner's device was shown %v, %v, and should have been shown %v", ids(rows), err, want)
	}
	asks := len(f.box.Asked())
	// A guest is shown the files the owner lets them see, and no other.
	_, theirs := f.letIn(t, f.token, acts.GuestGiven{Plugins: []string{"classics"}})
	rows, _, err = f.plugins.Rows(context.Background(), theirs, "")
	if want := []string{"classics/winners"}; err != nil || !slices.Equal(ids(rows), want) {
		t.Errorf("a guest let see one file was shown %v, %v", ids(rows), err)
	}
	// A device's question asks no file: it is answered from what is held.
	if len(f.box.Asked()) != asks {
		t.Errorf("a device's question had a file asked")
	}
	// A file taken out is shown to nobody, and is out of what a guest sees.
	if err := f.files.TakeOut(f.token, "classics"); err != nil {
		t.Fatal(err)
	}
	rows, _, _ = f.plugins.Rows(context.Background(), television, "")
	if want := []string{"winners/winners"}; !slices.Equal(ids(rows), want) {
		t.Errorf("after a file was taken out the owner's device was shown %v", ids(rows))
	}
	if rows, _, _ := f.plugins.Rows(context.Background(), theirs, ""); len(rows) != 0 {
		t.Errorf("after their one file was taken out a guest was shown %v", ids(rows))
	}
	if guests := f.records.Guests(); len(guests) != 1 || len(guests[0].Plugins) != 0 {
		t.Errorf("the guest still sees %v", guests[0].Plugins)
	}
	if err := f.files.TakeOut(f.token, "classics"); !errors.Is(err, domain.ErrNoSuchFilePlugin) {
		t.Errorf("a file taken out twice: %v", err)
	}
	if _, err := f.files.Try(context.Background(), f.token, "classics"); !errors.Is(err, domain.ErrNoSuchFilePlugin) {
		t.Errorf("a file that is not there, tried: %v", err)
	}
}

func TestAFailureKeepsTheLastGoodAnswerAndItsWordsAreNotLogged(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.answering(winnersRows, nil)
	if _, err := f.files.Try(context.Background(), f.token, "winners"); err != nil {
		t.Fatal(err)
	}
	good := f.clock.Now()
	for what, c := range map[string]struct {
		answer string
		err    error
		said   string
	}{
		"an error of its own":       {"", &domain.FileSaid{Text: "TypeError: a line\nthat forges another"}, "TypeError: a line\nthat forges another"},
		"its time was over":         {"", domain.ErrBoxEnded, ""},
		"its box broke":             {"", domain.ErrBoxFell, ""},
		"an answer that is no rows": {`{"titles": []}`, nil, ""},
	} {
		f.clock.Advance(time.Minute)
		f.answering(c.answer, c.err)
		asked, err := f.files.Try(context.Background(), f.token, "winners")
		if err != nil {
			t.Fatal(err)
		}
		if asked.Why == nil || !asked.WhyAt.Equal(f.clock.Now()) || asked.Said != c.said {
			t.Errorf("%s: what went wrong is held as %v at %v, said %q", what, asked.Why, asked.WhyAt, asked.Said)
		}
		if len(asked.Rows) != 1 || !asked.At.Equal(good) {
			t.Errorf("%s: the last good answer is gone: %v of %v", what, ids(asked.Rows), asked.At)
		}
		if rows, _, _ := f.plugins.Rows(context.Background(), television, ""); !slices.Equal(ids(rows), []string{"winners/winners"}) {
			t.Errorf("%s: a device was shown %v", what, ids(rows))
		}
	}
	// What went wrong is told to the log in the server's words, and what
	// the file said is in none of them.
	said := f.said()
	if len(said) != 4 {
		t.Fatalf("the log was told %q", said)
	}
	for _, line := range said {
		if !strings.HasPrefix(line, "the file plugin winners: ") || strings.Contains(line, "forges") || strings.Contains(line, "\n") {
			t.Errorf("the log was told %q", line)
		}
	}
	// An answer again, and nothing of the failure is left.
	f.answering(`{"rows": []}`, nil)
	asked, _ := f.files.Try(context.Background(), f.token, "winners")
	if asked.Why != nil || asked.Said != "" || !asked.WhyAt.IsZero() || len(asked.Rows) != 0 || asked.Failures != 0 {
		t.Errorf("after an answer: %+v", asked)
	}
	states, err := f.files.All(f.token)
	if err != nil || len(states) != 1 || states[0].Name != "winners" || states[0].Asked.Why != nil || states[0].Shadowed {
		t.Errorf("the list: %+v, %v", states, err)
	}
}

// A pasted reply of an assistant's, the file in one block of code: what is
// shown, hashed and kept is the block's inside, and nothing else of the
// reply.
func TestAPastedRepliesBlockIsWhatIsShownAndKept(t *testing.T) {
	f := withFiles(t, true)
	reply := "Here is your file. It asks lists.example.org alone.\r\n\r\n```js\r\n" + strings.ReplaceAll(winners, "\n", "\r\n") + "```\r\n\r\nPaste it whole.\r\n"
	shown, err := f.files.Read(f.token, reply)
	if err != nil || shown.Text != winners || shown.Hash != domain.FileHash(winners) || shown.Name != "winners" {
		t.Fatalf("a reply with one block is shown as %q of hash %s, %v", shown.Text, shown.Hash, err)
	}
	// The approval sends back what was shown, which is the file alone.
	if _, err := f.files.Approve(f.token, password, home, shown.Text, shown.Hash); err != nil {
		t.Fatal(err)
	}
	if kept := f.records.Files(); len(kept) != 1 || kept[0].Text != winners || strings.Contains(kept[0].Text, "Paste it whole") {
		t.Errorf("what is kept of a pasted reply: %+v", kept)
	}
	// Two blocks, and a block that does not end, are refused as they are
	// read, and nothing is kept of either.
	other := fileOf("others", "1")
	for what, c := range map[string]struct {
		pasted string
		want   error
	}{
		"two blocks":      {"```js\n" + other + "```\n```js\n" + fileOf("more", "1") + "```\n", domain.ErrReplyHasTwo},
		"a reply cut off": {"Here it is:\n```js\n" + other, domain.ErrReplyCut},
	} {
		if _, err := f.files.Read(f.token, c.pasted); err != c.want {
			t.Errorf("%s: read as %v", what, err)
		}
		if _, err := f.files.Approve(f.token, password, home, c.pasted, domain.FileHash(c.pasted)); err != c.want {
			t.Errorf("%s: approved as %v", what, err)
		}
	}
	if kept := f.records.Files(); len(kept) != 1 {
		t.Errorf("a refused reply left %d files kept", len(kept))
	}
	// A block whose inside is no file is refused in the head's own words.
	if _, err := f.files.Read(f.token, "```sh\ncurl example.org\n```\n"); err != domain.ErrNoManifest {
		t.Errorf("a block that is no file: %v", err)
	}
}

// What was left out of an answer is held with it, for the owner: of the
// rows that are shown, and of an answer that was none.
func TestWhatWasLeftOutOfAnAnswerIsHeldForItsOwner(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.answering(`{"rows": [{"id": "winners", "name": "Festival winners", "titles": [{"kind": "movie", "ids": {"imdb": "tt0000001"}}, {"kind": "movie"}]}, {"id": "No Id", "name": "A row", "titles": []}]}`, nil)
	asked, err := f.files.Try(context.Background(), f.token, "winners")
	want := []domain.LeftOut{{Why: domain.LeftTitleIMDb, Row: 1, Count: 1}, {Why: domain.LeftRowID, Row: 2, Count: 1}}
	if err != nil || asked.Why != nil || len(asked.Rows) != 1 || !slices.Equal(asked.Left, want) {
		t.Fatalf("an answer with something left out: %+v, %v", asked, err)
	}
	// An answer that is none, since its one row was left out: why is held
	// with the failure, and the rows of before are still shown.
	f.answering(`{"rows": [{"id": "No Id", "name": "A row", "titles": []}]}`, nil)
	asked, err = f.files.Try(context.Background(), f.token, "winners")
	if err != nil || asked.Why != domain.ErrFileAnswerWrong || len(asked.Rows) != 1 || !slices.Equal(asked.Left, []domain.LeftOut{{Why: domain.LeftRowID, Row: 1, Count: 1}}) {
		t.Fatalf("an answer whose every row was left out: %+v, %v", asked, err)
	}
	// A failure of another kind says nothing of what was left out before,
	// and neither does a whole answer.
	f.answering("", domain.ErrBoxEnded)
	if asked, _ = f.files.Try(context.Background(), f.token, "winners"); asked.Left != nil {
		t.Errorf("a file whose time was over is said to have left out %+v", asked.Left)
	}
	f.answering(winnersRows, nil)
	if asked, _ = f.files.Try(context.Background(), f.token, "winners"); asked.Left != nil || asked.Why != nil {
		t.Errorf("a whole answer is said to have left out %+v", asked.Left)
	}
	// None of it is the log's.
	for _, line := range f.said() {
		if strings.Contains(line, "row 1") || strings.Contains(line, "row 2") {
			t.Errorf("the log was told %q", line)
		}
	}
}

// asks is how many times the box was handed a file.
func (f *filed) asks() int { return len(f.box.Asked()) }

func TestTheFilesAreAskedOnTheServersOwnClock(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.answering(winnersRows, nil)
	tick := func(after time.Duration, want int, what string) {
		t.Helper()
		f.clock.Advance(after)
		f.files.Tick(context.Background())
		if f.asks() != want {
			t.Fatalf("%s: the file was asked %d times, and should have been %d", what, f.asks(), want)
		}
	}
	tick(0, 0, "at the start")
	tick(domain.FileAskFirst-time.Second, 0, "a little after the start, and not yet")
	tick(time.Second, 1, "a little after the start")
	tick(time.Minute, 1, "a minute after it answered")
	tick(domain.FileAskEvery-time.Minute-time.Second, 1, "a second before its time")
	tick(time.Second, 2, "at its time")
	// A failure is tried again sooner, and each time after twice as long.
	f.answering("", domain.ErrBoxEnded)
	tick(domain.FileAskEvery, 3, "at its time again, and it fails")
	asked := 3
	for _, wait := range []time.Duration{15 * time.Minute, 30 * time.Minute, time.Hour, 2 * time.Hour, 4 * time.Hour, 6 * time.Hour, 6 * time.Hour} {
		tick(wait-time.Second, asked, fmt.Sprintf("a second before %v after a failure", wait))
		asked++
		tick(time.Second, asked, fmt.Sprintf("%v after a failure", wait))
	}
	// And its rows of before the failures are still shown.
	if rows, _, _ := f.plugins.Rows(context.Background(), television, ""); len(rows) != 1 {
		t.Errorf("after eight failures a device was shown %v", ids(rows))
	}
	// Once it answers it is asked at its own time again.
	f.answering(winnersRows, nil)
	tick(domain.FileAskEvery, asked+1, "at its time, and it answers")
	tick(domain.FileAskEvery-time.Second, asked+1, "a second before its time, after it answered")
	tick(time.Second, asked+2, "at its time, after it answered")
	// The owner's own ask counts: the clock asks again its time after that.
	f.clock.Advance(time.Hour)
	if _, err := f.files.Try(context.Background(), f.token, "winners"); err != nil {
		t.Fatal(err)
	}
	tick(domain.FileAskEvery-time.Second, asked+3, "a second before its time, after the owner asked")
	tick(time.Second, asked+4, "at its time, after the owner asked")
}

func TestANewTextOfAFileBeginsWithNothing(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.answering(winnersRows, nil)
	if _, err := f.files.Try(context.Background(), f.token, "winners"); err != nil {
		t.Fatal(err)
	}
	f.approve(t, fileOf("winners", "2", "films.example.com"))
	// The rows another text gave are not this one's.
	if rows, _, _ := f.plugins.Rows(context.Background(), television, ""); len(rows) != 0 {
		t.Errorf("a new text was shown with the old one's rows: %v", ids(rows))
	}
	if states, _ := f.files.All(f.token); len(states) != 1 || len(states[0].Asked.Rows) != 0 || !states[0].Asked.At.IsZero() {
		t.Errorf("a new text is listed with the old one's answer: %+v", states)
	}
	// And it is asked by the clock without waiting for the old one's time.
	before := f.asks()
	f.clock.Advance(domain.FileAskFirst)
	f.files.Tick(context.Background())
	if f.asks() != before+1 {
		t.Errorf("a new text was asked %d times by the clock", f.asks()-before)
	}
	// What it answered is its own, and is shown.
	if rows, _, _ := f.plugins.Rows(context.Background(), television, ""); !slices.Equal(ids(rows), []string{"winners/winners"}) {
		t.Errorf("after the new text answered a device was shown %v", ids(rows))
	}
	if states, _ := f.files.All(f.token); len(states) != 1 || states[0].Asked.Hash != states[0].Hash || len(states[0].Asked.Rows) != 1 {
		t.Errorf("after the new text answered it is listed as %+v", states)
	}
}

func TestFilePluginsSwitchedOffAreNeitherTakenNorAskedNorShown(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.answering(winnersRows, nil)
	if _, err := f.files.Try(context.Background(), f.token, "winners"); err != nil {
		t.Fatal(err)
	}
	// The same records, read by a server whose operator switched them off.
	off := acts.NewFiles(false, f.owner, f.records, f.records, nil, plugins.Files{}, f.box, f.internet, f.clock, t.Logf)
	f.plugins.ShowFiles(off)
	before := f.asks()
	if off.On() {
		t.Fatal("file plugins that are switched off say they are on")
	}
	if _, err := off.Read(f.token, winners); !errors.Is(err, domain.ErrFilePluginsOff) {
		t.Errorf("a file was read: %v", err)
	}
	if _, err := off.Approve(f.token, password, home, winners, domain.FileHash(winners)); !errors.Is(err, domain.ErrFilePluginsOff) {
		t.Errorf("a file was approved: %v", err)
	}
	if _, err := off.Try(context.Background(), f.token, "winners"); !errors.Is(err, domain.ErrFilePluginsOff) {
		t.Errorf("a file was tried: %v", err)
	}
	f.clock.Advance(domain.FileAskEvery)
	off.Tick(context.Background())
	if f.asks() != before {
		t.Errorf("a file was asked by the clock")
	}
	if rows := off.Rows(nil); len(rows) != 0 {
		t.Errorf("a file's rows are shown: %v", ids(rows))
	}
	if rows, _, _ := f.plugins.Rows(context.Background(), television, ""); len(rows) != 0 {
		t.Errorf("a device was shown %v", ids(rows))
	}
	// What is kept stays kept, is listed, and can be taken out.
	if states, err := off.All(f.token); err != nil || len(states) != 1 {
		t.Errorf("the list: %+v, %v", states, err)
	}
	if err := off.TakeOut(f.token, "winners"); err != nil || len(f.records.Files()) != 0 {
		t.Errorf("a kept file taken out: %v", err)
	}
	// And a server that was never given the acts shows nothing of files.
	var none *acts.Files
	if none.On() || none.Rows(nil) != nil {
		t.Error("no file plugins at all say they are on")
	}
}

// A service plugin that takes a kept file's name later is the one a device is
// answered from under that name: the file is neither asked nor shown.
func TestAFileWhoseNameAServicePluginTookIsNeitherAskedNorShown(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.answering(winnersRows, nil)
	if _, err := f.files.Try(context.Background(), f.token, "winners"); err != nil {
		t.Fatal(err)
	}
	if err := f.records.TurnOn(domain.PluginOn{Name: "winners", Kinds: []domain.Kind{domain.KindVersions}, Since: f.clock.Now()}); err != nil {
		t.Fatal(err)
	}
	before := f.asks()
	f.clock.Advance(domain.FileAskEvery)
	f.files.Tick(context.Background())
	if f.asks() != before {
		t.Error("the file was asked by the clock")
	}
	if rows := f.files.Rows(nil); len(rows) != 0 {
		t.Errorf("the file's rows are shown: %v", ids(rows))
	}
	if _, err := f.files.Try(context.Background(), f.token, "winners"); !errors.Is(err, domain.ErrNoSuchFilePlugin) {
		t.Errorf("the file was tried: %v", err)
	}
	if states, _ := f.files.All(f.token); len(states) != 1 || !states[0].Shadowed {
		t.Errorf("the list: %+v", states)
	}
}

// A guest is let see a plugin by its name. A service plugin is not turned on
// under the name of a file that is kept: a guest let see the file would see
// the plugin in its place, and the owner never said so.
func TestAServicePluginIsNotTurnedOnUnderAKeptFilesName(t *testing.T) {
	named := domain.NamedPlugin{Name: "winners", Address: "http://127.0.0.1:32727", Key: strings.Repeat("k", 32)}
	f := withFiles(t, true)
	f.approve(t, winners)
	id, err := f.guests.LetIn(f.token, acts.GuestGiven{Name: "A guest", LastDay: lastDay, Plugins: []string{"winners"}})
	if err != nil {
		t.Fatal(err)
	}
	f.calls.Say("winners", domain.About{Name: "Winners", Kinds: []domain.Kind{domain.KindRows}})
	// The same records, at a start after whoever runs the server named a
	// plugin of the file's name; and with file plugins switched off, where
	// what is kept is kept all the same.
	for _, on := range []bool{true, false} {
		files := acts.NewFiles(on, f.owner, f.records, f.records, []domain.NamedPlugin{named}, plugins.Files{}, f.box, f.internet, f.clock, t.Logf)
		asked := acts.NewPlugins(f.owner, []domain.NamedPlugin{named}, f.records, f.calls, secret.New(f.records, system.Random{}, f.clock), f.clock, t.Logf, f.playing, nil, f.guests)
		asked.ShowFiles(files)
		if err := f.owner.JustAsked(f.token); err != nil {
			t.Fatal(err)
		}
		if err := asked.TurnOn(context.Background(), f.token, "winners"); !errors.Is(err, domain.ErrPluginNameKept) {
			t.Fatalf("file plugins on: %v: a plugin turned on under a kept file's name: %v", on, err)
		}
		if turned := f.records.PluginsOn(); len(turned) != 0 {
			t.Fatalf("the plugin is on: %+v", turned)
		}
		// The file is taken out, and with it its name out of what the guest
		// sees: the plugin is turned on, and the guest does not see it.
		if !on {
			if err := files.TakeOut(f.token, "winners"); err != nil {
				t.Fatal(err)
			}
			if err := asked.TurnOn(context.Background(), f.token, "winners"); err != nil {
				t.Fatalf("once the file was taken out: %v", err)
			}
			if guest, _ := f.records.Guest(id); guest.Sees("winners") {
				t.Errorf("the guest sees the plugin that took the file's name: %v", guest.Plugins)
			}
		}
	}
}

func TestAGuestIsLetSeeAFileThatIsKeptAndNoOther(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	if _, err := f.guests.LetIn(f.token, acts.GuestGiven{Name: "A guest", LastDay: lastDay, Plugins: []string{"not-kept"}}); !errors.Is(err, domain.ErrNoSuchPlugin) {
		t.Errorf("a guest let see a file there is none of: %v", err)
	}
	id, err := f.guests.LetIn(f.token, acts.GuestGiven{Name: "A guest", LastDay: lastDay, Plugins: []string{"winners", "winners"}})
	if err != nil {
		t.Fatal(err)
	}
	if guest, _ := f.records.Guest(id); !slices.Equal(guest.Plugins, []string{"winners"}) {
		t.Errorf("the guest sees %v", guest.Plugins)
	}
}

// The files of one tick are asked together, and their answers are read one
// at a time: an answer is read whole before it is held to its bounds, in the
// server's own memory.
func TestOneAnswerIsReadAtATime(t *testing.T) {
	f := withFiles(t, true)
	for _, name := range []string{"winners", "classics", "others", "more"} {
		f.approve(t, fileOf(name, "1"))
	}
	var mu sync.Mutex
	now, most, read := 0, 0, 0
	f.reader.before = func() {
		mu.Lock()
		now++
		read++
		most = max(most, now)
		mu.Unlock()
		time.Sleep(30 * time.Millisecond)
		mu.Lock()
		now--
		mu.Unlock()
	}
	f.box.Answer = func(context.Context, string, time.Time, domain.Fetch) ([]byte, error) {
		return []byte(winnersRows), nil
	}
	f.clock.Advance(domain.FileAskFirst)
	f.files.Tick(context.Background())
	mu.Lock()
	defer mu.Unlock()
	if read != 4 || most != 1 {
		t.Errorf("%d answers were read, %d of them at once", read, most)
	}
}

// Two asks of one file do not run at once, and the files of one tick do.
func TestOneFileIsAskedOnceAtATime(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	f.approve(t, fileOf("classics", "1"))
	var mu sync.Mutex
	now, most := map[string]int{}, map[string]int{}
	together := 0
	started := make(chan struct{}, 8)
	goOn := make(chan struct{})
	f.box.Answer = func(_ context.Context, file string, _ time.Time, _ domain.Fetch) ([]byte, error) {
		mu.Lock()
		now[file]++
		most[file] = max(most[file], now[file])
		together = max(together, len(now))
		mu.Unlock()
		started <- struct{}{}
		<-goOn
		mu.Lock()
		if now[file]--; now[file] == 0 {
			delete(now, file)
		}
		mu.Unlock()
		return []byte(winnersRows), nil
	}
	f.clock.Advance(domain.FileAskFirst)
	var asks sync.WaitGroup
	asks.Go(func() { f.files.Tick(context.Background()) })
	<-started
	<-started
	for range 2 {
		asks.Go(func() { _, _ = f.files.Try(context.Background(), f.token, "winners") })
	}
	time.Sleep(50 * time.Millisecond)
	close(goOn)
	asks.Wait()
	mu.Lock()
	defer mu.Unlock()
	if most[winners] != 1 || together != 2 {
		t.Errorf("one file was asked %d times at once, and %d files were asked together", most[winners], together)
	}
	if f.asks() != 4 {
		t.Errorf("the box was handed a file %d times", f.asks())
	}
}

// An ask that its asker stopped waiting for says nothing of the file: it is
// no failure of the file's, and nothing is held of it.
func TestAnAskCutShortIsNoFailureOfTheFiles(t *testing.T) {
	f := withFiles(t, true)
	f.approve(t, winners)
	started, goOn := make(chan struct{}, 2), make(chan struct{})
	f.box.Answer = func(ctx context.Context, _ string, _ time.Time, _ domain.Fetch) ([]byte, error) {
		started <- struct{}{}
		select {
		case <-goOn:
			return []byte(winnersRows), nil
		case <-ctx.Done():
			// As a box does when whoever asked leaves: the child is killed.
			return nil, ctx.Err()
		}
	}
	// One ask runs. A second of the same file, whose asker waits no longer,
	// is cut before it began: the box is not handed the file for it.
	var first sync.WaitGroup
	first.Go(func() { _, _ = f.files.Try(context.Background(), f.token, "winners") })
	<-started
	left, leave := context.WithCancel(context.Background())
	leave()
	if asked, err := f.files.Try(left, f.token, "winners"); !errors.Is(err, domain.ErrFileAskCut) || asked.Failures != 0 {
		t.Errorf("an ask whose asker had left before its turn: %+v, %v", asked, err)
	}
	if f.asks() != 1 {
		t.Errorf("the box was handed the file %d times", f.asks())
	}
	close(goOn)
	first.Wait()
	// And one whose asker leaves while the file runs.
	goOn = make(chan struct{})
	leaving, leave := context.WithCancel(context.Background())
	var second sync.WaitGroup
	second.Go(func() {
		if asked, err := f.files.Try(leaving, f.token, "winners"); !errors.Is(err, domain.ErrFileAskCut) || asked.Failures != 0 {
			t.Errorf("an ask whose asker left while the file ran: %+v, %v", asked, err)
		}
	})
	<-started
	leave()
	second.Wait()
	// The clock's own, at the server's end, the same.
	f.clock.Advance(domain.FileAskEvery)
	ending, end := context.WithCancel(context.Background())
	var third sync.WaitGroup
	third.Go(func() { f.files.Tick(ending) })
	<-started
	end()
	third.Wait()
	states, err := f.files.All(f.token)
	if err != nil || len(states) != 1 {
		t.Fatal(err)
	}
	if asked := states[0].Asked; asked.Why != nil || asked.Failures != 0 || len(asked.Rows) != 1 || len(f.said()) != 0 {
		t.Errorf("after three asks that were cut short the file is held as %+v, and the log was told %q", asked, f.said())
	}
	if f.asks() != 3 {
		t.Errorf("the box was handed the file %d times", f.asks())
	}
}
