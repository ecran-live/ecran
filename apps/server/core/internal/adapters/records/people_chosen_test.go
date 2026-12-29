package records_test

import (
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of the files of a person's list and of what they chose: a
// word of a device's leads out of the folder; a file that cannot be read is
// started over; a file grows past what is read of it; a track's own name,
// which a file's maker wrote, is read back as anything but text within its
// bounds; what was kept of a guest stays when the guest goes.

// aList is a list as the acts would hand it to be kept: so many films put
// on, and one taken off.
func aList(t *testing.T, films int) domain.MyList {
	t.Helper()
	kept := domain.MyList{ID: "00112233aabbccdd"}
	for i := range films + 1 {
		ago, state := int64(i*60), "on"
		if i == films {
			state = "off"
		}
		line, err := domain.ReadListLine(domain.Title{Kind: domain.Movie, IMDb: fmt.Sprintf("tt%07d", 63350+i)}, state, &ago, since)
		if err != nil {
			t.Fatal(err)
		}
		kept, _ = kept.Told([]domain.ListLine{line})
	}
	return kept
}

// someChoices are choices as the acts would hand them to be kept: each of
// the three, what was cleared, and the tracks of two titles.
func someChoices(t *testing.T) domain.Choices {
	t.Helper()
	ago := func(seconds int64) *int64 { return &seconds }
	so, language, name, six := true, "pt-br", "Comentário & more", 6
	subtitles, err1 := domain.ReadSubtitlesChoice(nil, &so, ago(300), since)
	look, err2 := domain.ReadLookChoice("large", &so, ago(200), since)
	intros, err3 := domain.ReadIntrosChoice(&so, ago(100), since)
	cleared, err4 := domain.ReadCleared(ago(900), since)
	first, err5 := domain.ReadTrackChoice("tt0063350", &domain.WishSaid{Language: &language, Name: &name, Channels: &six}, &domain.WishSaid{Off: &so}, ago(60), since)
	second, err6 := domain.ReadTrackChoice("tt0108778", &domain.WishSaid{}, &domain.WishSaid{Language: &language, Forced: &so, Sounds: &so}, ago(30), since)
	if err := errors.Join(err1, err2, err3, err4, err5, err6); err != nil {
		t.Fatal(err)
	}
	kept, _ := domain.Choices{ID: "00112233aabbccdd"}.Told(domain.ChoicesTold{Subtitles: &subtitles, Look: &look, Intros: &intros, Cleared: &cleared, Tracks: []domain.TrackChoice{first, second}})
	return kept
}

// A profile's list and what it chose outlive the server, each under whose
// it is: every device calls its first profile by the same id.
func TestAProfilesListAndChoicesOutliveTheServerEachUnderWhoseItIs(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	people := f.People()
	if none, err := people.MyList("", "everyone"); err != nil || len(none.Lines) != 0 || none.ID != "" {
		t.Fatalf("no list kept yet: %+v %v", none, err)
	}
	if none, err := people.Choices("", "everyone"); err != nil || !reflect.DeepEqual(none, domain.Choices{}) {
		t.Fatalf("no choices kept yet: %+v %v", none, err)
	}
	if below(t, dir) != nil {
		t.Fatal("a look made a file")
	}
	homes, anas, chosen := aList(t, 2), aList(t, 1), someChoices(t)
	if err := errors.Join(people.KeepMyList("", "everyone", homes), people.KeepMyList("ana", "everyone", anas),
		people.KeepChoices("", "everyone", chosen), people.KeepChoices("ana", "everyone", domain.Choices{ID: "aabbccdd00112233"})); err != nil {
		t.Fatal(err)
	}
	f.Close()
	again := open(t, dir).People()
	if got, err := again.MyList("", "everyone"); err != nil || !reflect.DeepEqual(got, homes) {
		t.Fatalf("the home's list:\n got  %+v\n want %+v (%v)", got, homes, err)
	}
	if got, err := again.MyList("ana", "everyone"); err != nil || !reflect.DeepEqual(got, anas) {
		t.Fatalf("a guest's list: %+v %v", got, err)
	}
	if got, err := again.Choices("", "everyone"); err != nil || !reflect.DeepEqual(got, chosen) {
		t.Fatalf("the home's choices:\n got  %+v\n want %+v (%v)", got, chosen, err)
	}
	if got, err := again.Choices("ana", "everyone"); err != nil || got.ID != "aabbccdd00112233" || got.Subtitles != nil || len(got.Tracks) != 0 {
		t.Fatalf("a guest's choices: %+v %v", got, err)
	}
	if got, err := again.MyList("ion", "everyone"); err != nil || len(got.Lines) != 0 {
		t.Fatalf("another guest's: %+v %v", got, err)
	}
	want := []string{
		hexOf("ana") + "/" + hexOf("everyone") + ".choices.json", hexOf("ana") + "/" + hexOf("everyone") + ".list.json",
		"home/" + hexOf("everyone") + ".choices.json", "home/" + hexOf("everyone") + ".list.json",
	}
	if got := below(t, dir); !slices.Equal(got, want) {
		t.Fatalf("the files: %v", got)
	}
	// What is written of a list names no title by anything but its id.
	text, _ := os.ReadFile(filepath.Join(dir, "people", "home", hexOf("everyone")+".list.json"))
	for _, member := range []string{`"imdb": "tt0063350"`, `"state": "on"`, `"state": "off"`, `"at": "2030-01-01T12:00:00Z"`, `"changes": 3`} {
		if !strings.Contains(string(text), member) {
			t.Errorf("the list's file has no %s:\n%s", member, text)
		}
	}
	for _, member := range []string{"name", "device", "title", "position"} {
		if strings.Contains(string(text), member) {
			t.Errorf("the list's file says %q:\n%s", member, text)
		}
	}
	// A track's own name is the one text of somebody else's in the file of
	// choices, and is there as it came.
	text, _ = os.ReadFile(filepath.Join(dir, "people", "home", hexOf("everyone")+".choices.json"))
	for _, member := range []string{`"name": "Comentário & more"`, `"language": "pt-br"`, `"channels": 6`, `"off": true`, `"size": "large"`, `"skip": true`, `"audio": {}`, `"forced": true`, `"sounds": true`} {
		if !strings.Contains(string(text), member) {
			t.Errorf("the choices' file has no %s:\n%s", member, text)
		}
	}
	for _, member := range []string{`"device"`, `"title"`, `"kind"`} {
		if strings.Contains(string(text), member) {
			t.Errorf("the choices' file says %s:\n%s", member, text)
		}
	}
}

// No word of a device's is the name of a list's or a choices' file: an id
// that is a path stays in the folder, and two ids that differ in their
// capitals are two files.
func TestNoWordOfADevicesIsAListsFilesName(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	for _, profile := range []string{"../../escaped", "Second", "second", "a/b"} {
		if err := errors.Join(people.KeepMyList("../guest", profile, aList(t, 1)), people.KeepChoices("../guest", profile, someChoices(t))); err != nil {
			t.Fatal(err)
		}
	}
	names := below(t, dir)
	if len(names) != 8 {
		t.Fatalf("the files: %v", names)
	}
	for _, name := range names {
		if !strings.HasPrefix(name, hexOf("../guest")+"/") || strings.Contains(name, "..") || strings.Count(name, "/") != 1 {
			t.Errorf("a file named by a device's word: %s", name)
		}
	}
	if outside, _ := filepath.Glob(filepath.Join(dir, "*escaped*")); len(outside) != 0 {
		t.Fatalf("a file outside the folder of what people watched: %v", outside)
	}
}

// A file that cannot be read as a list is left as it is and said to be so,
// by its name on the disk; set aside, it is still what it was, and the list
// begins empty.
func TestAFileOfAListThatIsNotOneIsLeftAsItIs(t *testing.T) {
	one := func(change int, more string) string {
		return fmt.Sprintf(`{"kind":"movie","imdb":"tt00633%02d","state":"on","at":"2030-01-01T12:00:00Z","change":%d%s}`, change, change, more)
	}
	whole := func(lines ...string) string {
		return `{"version":1,"id":"00112233aabbccdd","changes":3,"lines":[` + strings.Join(lines, ",") + `]}`
	}
	many := func(n int, state string) string {
		lines := make([]string, n)
		for i := range lines {
			lines[i] = fmt.Sprintf(`{"kind":"series","imdb":"tt%07d","state":"%s","at":"2030-01-01T12:00:00Z","change":%d}`, i+1, state, i+1)
		}
		return `{"version":1,"id":"00112233aabbccdd","changes":999,"lines":[` + strings.Join(lines, ",") + `]}`
	}
	for name, c := range map[string]struct {
		text string
		good bool
	}{
		"as it is written":                {whole(one(1, ""), strings.Replace(one(3, ""), `"on"`, `"off"`, 1)), true},
		"none":                            {whole(), true},
		"as many on it as a list has":     {many(domain.MyListMost, "on"), true},
		"as many lines as are kept":       {many(domain.MyListLinesMost, "off"), true},
		"cut short":                       {whole(one(1, ""))[:60], false},
		"not JSON":                        {"a list", false},
		"of another version":              {strings.Replace(whole(one(1, "")), `"version":1`, `"version":2`, 1), false},
		"a member nobody knows":           {whole(one(1, `,"name":"A film"`)), false},
		"a member of the file's":          {strings.Replace(whole(), `"changes":3`, `"changes":3,"owner":"x"`, 1), false},
		"no keeping said":                 {strings.Replace(whole(one(1, "")), `"id":"00112233aabbccdd"`, `"id":""`, 1), false},
		"a keeping that is no word":       {strings.Replace(whole(one(1, "")), `00112233aabbccdd`, `../../../etc/pass`, 1), false},
		"a state there is none of":        {whole(strings.Replace(one(1, ""), `"on"`, `"wanted"`, 1)), false},
		"a place's state":                 {whole(strings.Replace(one(1, ""), `"on"`, `"left"`, 1)), false},
		"a title that is none":            {whole(strings.Replace(one(1, ""), `tt0063301`, `../x`, 1)), false},
		"a kind there is none of":         {whole(strings.Replace(one(1, ""), `"movie"`, `"episode"`, 1)), false},
		"no moment":                       {whole(strings.Replace(one(1, ""), `"at":"2030-01-01T12:00:00Z",`, ``, 1)), false},
		"two of one title":                {whole(one(1, ""), strings.Replace(one(2, ""), `tt0063302`, `tt0063301`, 1)), false},
		"a change counted twice":          {whole(one(2, ""), strings.Replace(one(3, ""), `"change":3`, `"change":2`, 1)), false},
		"a change the file did not count": {whole(one(4, "")), false},
		"a change that is none":           {whole(one(0, "")), false},
		"more on it than a list has":      {many(domain.MyListMost+1, "on"), false},
		"more lines than are kept":        {many(domain.MyListLinesMost+1, "off"), false},
		"larger than is read":             {whole(one(1, "")) + strings.Repeat(" ", 64<<10), false},
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			folder := filepath.Join(dir, "people", "home")
			file := filepath.Join(folder, hexOf("everyone")+".list.json")
			if err := errors.Join(os.MkdirAll(folder, 0o700), os.WriteFile(file, []byte(c.text), 0o600)); err != nil {
				t.Fatal(err)
			}
			people := open(t, dir).People()
			got, err := people.MyList("", "everyone")
			if c.good {
				if err != nil {
					t.Fatalf("%v", err)
				}
				return
			}
			if !errors.Is(err, domain.ErrListUnreadable) || len(got.Lines) != 0 {
				t.Fatalf("%+v %v", got, err)
			}
			if !strings.Contains(err.Error(), "home/"+hexOf("everyone")+".list.json") && !strings.Contains(err.Error(), `home\`+hexOf("everyone")+".list.json") {
				t.Errorf("the failure does not name the file: %v", err)
			}
			if left, _ := os.ReadFile(file); string(left) != c.text {
				t.Fatal("the file was changed by being read")
			}
			if err := people.SetMyListAside("", "everyone"); err != nil {
				t.Fatal(err)
			}
			if aside, _ := os.ReadFile(file + ".unreadable"); string(aside) != c.text {
				t.Fatal("what was set aside is not what was there")
			}
			if none, err := people.MyList("", "everyone"); err != nil || len(none.Lines) != 0 {
				t.Fatalf("after it was set aside: %+v %v", none, err)
			}
		})
	}
}

// A file that cannot be read as choices is left as it is, the same way: a
// track's own name is held as it is read back, as it was when it was told.
func TestAFileOfChoicesThatIsNotOneIsLeftAsItIs(t *testing.T) {
	const at = `"at":"2030-01-01T12:00:00Z"`
	track := func(change int, audio string) string {
		return fmt.Sprintf(`{"imdb":"tt00633%02d","audio":%s,%s,"change":%d}`, change, audio, at, change)
	}
	whole := func(members string, tracks ...string) string {
		return `{"version":1,"id":"00112233aabbccdd","changes":9,` + members + `"tracks":[` + strings.Join(tracks, ",") + `]}`
	}
	english := `{"language":"en"}`
	longest := strings.Repeat("ș", domain.TrackNameMaxCharacters)
	many := make([]string, domain.TrackChoicesMost+1)
	for i := range many {
		many[i] = fmt.Sprintf(`{"imdb":"tt%07d","audio":{},%s,"change":%d}`, i+1, at, i+1)
	}
	for name, c := range map[string]struct {
		text string
		good bool
	}{
		"as it is written": {whole(`"subtitles":{"language":"ro",`+at+`,"change":1},"look":{"size":"small","background":false,`+at+`,"change":2},"intros":{"skip":false,`+at+`,"change":3},"cleared":{"at":"2029-12-31T12:00:00Z","change":4},`,
			track(5, english), track(7, `{"name":"`+longest+`","channels":64}`)), true},
		"nothing chosen":                    {whole(``), true},
		"subtitles off":                     {whole(`"subtitles":{"off":true,` + at + `,"change":1},`), true},
		"subtitles chosen away for a title": {whole(``, `{"imdb":"tt0063350","subtitles":{"off":true},`+at+`,"change":1}`), true},
		"as many titles as are kept":        {`{"version":1,"id":"00112233aabbccdd","changes":999,"tracks":[` + strings.Join(many[:domain.TrackChoicesMost], ",") + `]}`, true},

		"cut short":                             {whole(``, track(1, english))[:70], false},
		"not JSON":                              {"choices", false},
		"of another version":                    {strings.Replace(whole(``), `"version":1`, `"version":2`, 1), false},
		"a member nobody knows":                 {whole(`"sound":{"level":1},`), false},
		"a member of a track's":                 {whole(``, strings.Replace(track(1, english), `"imdb"`, `"device":"The television","imdb"`, 1)), false},
		"no keeping said":                       {strings.Replace(whole(``), `"id":"00112233aabbccdd"`, `"id":""`, 1), false},
		"a keeping that is no word":             {strings.Replace(whole(``), `00112233aabbccdd`, `../../../etc/pass`, 1), false},
		"subtitles of a language and off":       {whole(`"subtitles":{"language":"ro","off":true,` + at + `,"change":1},`), false},
		"subtitles of nothing":                  {whole(`"subtitles":{` + at + `,"change":1},`), false},
		"subtitles of a language with a region": {whole(`"subtitles":{"language":"pt-br",` + at + `,"change":1},`), false},
		"a size there is none of":               {whole(`"look":{"size":"huge","background":false,` + at + `,"change":1},`), false},
		"a look at no moment":                   {whole(`"look":{"size":"large","background":false,"change":1},`), false},
		"intros at a change that is none":       {whole(`"intros":{"skip":true,` + at + `,"change":0},`), false},
		"cleared at a change not counted":       {whole(`"cleared":{` + at + `,"change":10},`), false},
		"two choices at one change":             {whole(`"look":{"size":"large","background":false,` + at + `,"change":2},"intros":{"skip":true,` + at + `,"change":2},`), false},
		"a track at a choice's change":          {whole(`"intros":{"skip":true,`+at+`,"change":1},`, track(1, english)), false},
		"a title that is none":                  {whole(``, strings.Replace(track(1, english), `tt0063301`, `../x`, 1)), false},
		"tracks with nothing chosen":            {whole(``, `{"imdb":"tt0063350",`+at+`,"change":1}`), false},
		"a name one longer than may be":         {whole(``, track(1, `{"name":"`+longest+`ș"}`)), false},
		"a name with a line break":              {whole(``, track(1, `{"name":"Commentary\nby its makers"}`)), false},
		"a language in capitals":                {whole(``, track(1, `{"language":"EN"}`)), false},
		"more channels than may be":             {whole(``, track(1, `{"channels":65}`)), false},
		"sound that is forced":                  {whole(``, track(1, `{"language":"en","forced":true}`)), false},
		"sound chosen away":                     {whole(``, track(1, `{"off":true}`)), false},
		"subtitles off and of a language":       {whole(``, `{"imdb":"tt0063350","subtitles":{"off":true,"language":"en"},`+at+`,"change":1}`), false},
		"subtitles with channels":               {whole(``, `{"imdb":"tt0063350","subtitles":{"language":"en","channels":2},`+at+`,"change":1}`), false},
		"a track at no moment":                  {whole(``, strings.Replace(track(1, english), at+",", "", 1)), false},
		"two of one title":                      {whole(``, track(1, english), strings.Replace(track(2, english), `tt0063302`, `tt0063301`, 1)), false},
		"a track before the one before it":      {whole(``, track(3, english), track(2, english)), false},
		"a track's change counted twice":        {whole(``, track(2, english), strings.Replace(track(3, english), `"change":3`, `"change":2`, 1)), false},
		"a change the file did not count":       {whole(``, track(10, english)), false},
		"chosen before it was cleared":          {whole(`"cleared":{"at":"2030-01-01T12:00:01Z","change":1},`, track(2, english)), false},
		"chosen as it was cleared":              {whole(`"cleared":{`+at+`,"change":1},`, track(2, english)), false},
		"more titles than are kept":             {`{"version":1,"id":"00112233aabbccdd","changes":999,"tracks":[` + strings.Join(many, ",") + `]}`, false},
		"larger than is read":                   {whole(``) + strings.Repeat(" ", 512<<10), false},
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			folder := filepath.Join(dir, "people", "home")
			file := filepath.Join(folder, hexOf("everyone")+".choices.json")
			if err := errors.Join(os.MkdirAll(folder, 0o700), os.WriteFile(file, []byte(c.text), 0o600)); err != nil {
				t.Fatal(err)
			}
			people := open(t, dir).People()
			got, err := people.Choices("", "everyone")
			if c.good {
				if err != nil {
					t.Fatalf("%v", err)
				}
				return
			}
			if !errors.Is(err, domain.ErrChoicesUnreadable) || !reflect.DeepEqual(got, domain.Choices{}) {
				t.Fatalf("%+v %v", got, err)
			}
			if !strings.Contains(err.Error(), "home/"+hexOf("everyone")+".choices.json") && !strings.Contains(err.Error(), `home\`+hexOf("everyone")+".choices.json") {
				t.Errorf("the failure does not name the file: %v", err)
			}
			// What the file said, a track's name among it, is in no failure:
			// the sentence goes to the log.
			if strings.Contains(err.Error(), "Commentary") || strings.Contains(err.Error(), "ș") {
				t.Errorf("the failure says what the file said: %v", err)
			}
			if left, _ := os.ReadFile(file); string(left) != c.text {
				t.Fatal("the file was changed by being read")
			}
			if err := people.SetChoicesAside("", "everyone"); err != nil {
				t.Fatal(err)
			}
			if aside, _ := os.ReadFile(file + ".unreadable"); string(aside) != c.text {
				t.Fatal("what was set aside is not what was there")
			}
			if none, err := people.Choices("", "everyone"); err != nil || !reflect.DeepEqual(none, domain.Choices{}) {
				t.Fatalf("after it was set aside: %+v %v", none, err)
			}
		})
	}
}

// Nothing is written of a list or of choices that would not be read again;
// and the most there may be of either, each as long as it may be, is
// written and read.
func TestAListAndChoicesAreNeverWrittenLargerThanTheyAreRead(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	// The most there may be: every line with the longest id and the latest
	// change there is, every track with two names of the longest
	// characters there are.
	late := since.Add(123456789 * time.Nanosecond)
	fullList := domain.MyList{ID: "00112233aabbccdd", Changes: 1<<64 - 1}
	for i := range domain.MyListLinesMost {
		state := domain.ListOff
		if i < domain.MyListMost {
			state = domain.ListOn
		}
		fullList.Lines = append(fullList.Lines, domain.ListLine{Title: domain.Title{Kind: domain.Series, IMDb: fmt.Sprintf("tt%010d", i+1)}, State: state, At: late, Change: 1<<64 - 1 - uint64(domain.MyListLinesMost-i)})
	}
	longest := strings.Repeat("\U0001F3AC", domain.TrackNameMaxCharacters)
	heard := domain.TrackWish{Language: "abc-12345678-12345678-12345678", Name: longest, Channels: domain.TrackChannelsMost}
	shown := domain.TrackWish{Language: "abc-12345678-12345678-12345678", Name: longest, Forced: true, Sounds: true}
	full := domain.Choices{ID: "00112233aabbccdd", Changes: 1<<64 - 1}
	for i := range domain.TrackChoicesMost {
		track, err := domain.NewTrackChoice(fmt.Sprintf("tt%010d", i+1), &heard, &shown)
		if err != nil {
			t.Fatal(err)
		}
		track.Chosen = domain.Chosen{At: late, Change: 1<<64 - 1 - uint64(domain.TrackChoicesMost-i)}
		full.Tracks = append(full.Tracks, track)
	}
	if err := errors.Join(people.KeepMyList("", "everyone", fullList), people.KeepChoices("", "everyone", full)); err != nil {
		t.Fatalf("the most there may be: %v", err)
	}
	if got, err := people.MyList("", "everyone"); err != nil || !reflect.DeepEqual(got, fullList) {
		t.Fatalf("the fullest list, read again: %d lines, %v", len(got.Lines), err)
	}
	if got, err := people.Choices("", "everyone"); err != nil || !reflect.DeepEqual(got, full) {
		t.Fatalf("the fullest choices, read again: %d titles, %v", len(got.Tracks), err)
	}
	// More than the acts would ever hand over.
	large := domain.MyList{ID: fullList.ID}
	for n := 1; n <= 2000; n++ {
		large.Changes++
		large.Lines = append(large.Lines, domain.ListLine{Title: domain.Title{Kind: domain.Movie, IMDb: fmt.Sprintf("tt%07d", n)}, State: domain.ListOff, At: since, Change: large.Changes})
	}
	larger := domain.Choices{ID: full.ID}
	for n := 1; n <= 1000; n++ {
		larger.Changes++
		larger.Tracks = append(larger.Tracks, domain.TrackChoice{IMDb: fmt.Sprintf("tt%07d", n), Audio: &heard, Subtitles: &shown, Chosen: domain.Chosen{At: since, Change: larger.Changes}})
	}
	if err := people.KeepMyList("", "everyone", large); !errors.Is(err, domain.ErrRecordsFull) {
		t.Fatalf("a list's file larger than is read: %v", err)
	}
	if err := people.KeepChoices("", "everyone", larger); !errors.Is(err, domain.ErrRecordsFull) {
		t.Fatalf("a choices' file larger than is read: %v", err)
	}
	if got, err := people.MyList("", "everyone"); err != nil || !reflect.DeepEqual(got, fullList) {
		t.Fatalf("the list that was kept before: %v", err)
	}
	if got, err := people.Choices("", "everyone"); err != nil || !reflect.DeepEqual(got, full) {
		t.Fatalf("the choices that were kept before: %v", err)
	}
	if names := below(t, dir); len(names) != 2 {
		t.Fatalf("what a write that was refused left: %v", names)
	}
}

// A profile takes its list and what it chose along, and a guest everything
// under them; and each is named among what is kept, one that was set aside
// too.
func TestAProfileAndAGuestTakeTheirListsAndChoicesAlong(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	for i, of := range theFive() {
		// Of some a list alone is kept, and of some choices alone.
		var err error
		if i%2 == 0 {
			err = people.KeepMyList(of.Guest, of.Profile, aList(t, 1))
		} else {
			err = people.KeepChoices(of.Guest, of.Profile, someChoices(t))
		}
		if err != nil {
			t.Fatal(err)
		}
	}
	// One that could not be read and was set aside goes with its profile.
	if err := errors.Join(os.WriteFile(filepath.Join(dir, "people", "home", hexOf("third")+".list.json"), []byte("no list"), 0o600), people.SetMyListAside("", "third"),
		os.WriteFile(filepath.Join(dir, "people", "home", hexOf("third")+".choices.json"), []byte("no choices"), 0o600), people.SetChoicesAside("", "third")); err != nil {
		t.Fatal(err)
	}
	kept, err := people.StandingsKept()
	slices.SortFunc(kept, func(a, b domain.StandingsOf) int {
		return strings.Compare(a.Guest+"/"+a.Profile, b.Guest+"/"+b.Profile)
	})
	if want := append(theFive()[:2:2], append([]domain.StandingsOf{whose("", "third")}, theFive()[2:]...)...); err != nil || !slices.Equal(kept, want) {
		t.Fatalf("who something is kept of: %+v %v", kept, err)
	}
	if err := errors.Join(people.RemoveMyList("", "third"), people.RemoveChoices("", "third"), people.RemoveMyList("", "nobody"), people.RemoveChoices("", "nobody"),
		people.RemoveChoices("", "second"), people.RemoveStandingsUnder("ana")); err != nil {
		t.Fatal(err)
	}
	if got := below(t, dir); !slices.Equal(got, []string{hexOf("ion") + "/" + hexOf("everyone") + ".list.json", "home/" + hexOf("everyone") + ".list.json"}) {
		t.Fatalf("what is left: %v", got)
	}
	// Taking one out takes nothing of the other.
	if err := errors.Join(people.KeepChoices("", "everyone", someChoices(t)), people.RemoveMyList("", "everyone")); err != nil {
		t.Fatal(err)
	}
	if got, err := people.Choices("", "everyone"); err != nil || got.Look == nil {
		t.Fatalf("the choices, after the list went: %+v %v", got, err)
	}
}

// What a write that did not finish left behind is taken away at a start,
// and the list and the choices are what they were before it.
func TestWhatAnUnfinishedWriteOfAListOrOfChoicesLeftIsTakenAway(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	list, chosen := aList(t, 2), someChoices(t)
	if err := errors.Join(f.People().KeepMyList("", "everyone", list), f.People().KeepChoices("", "everyone", chosen)); err != nil {
		t.Fatal(err)
	}
	f.Close()
	left := []string{filepath.Join(dir, "people", "home", hexOf("everyone")+".list.json.new-123"), filepath.Join(dir, "people", "home", hexOf("everyone")+".choices.json.new-456")}
	for _, name := range left {
		if err := os.WriteFile(name, []byte(`{"version":1`), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	people := open(t, dir).People()
	for _, name := range left {
		if _, err := os.Stat(name); !errors.Is(err, fs.ErrNotExist) {
			t.Fatalf("%s is still there", filepath.Base(name))
		}
	}
	if got, err := people.MyList("", "everyone"); err != nil || !reflect.DeepEqual(got, list) {
		t.Fatalf("%+v %v", got, err)
	}
	if got, err := people.Choices("", "everyone"); err != nil || !reflect.DeepEqual(got, chosen) {
		t.Fatalf("%+v %v", got, err)
	}
	if of, _ := people.StandingsKept(); !slices.Equal(of, []domain.StandingsOf{{Guest: "", Profile: "everyone"}}) {
		t.Fatalf("who something is kept of: %+v", of)
	}
}
