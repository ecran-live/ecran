package domain_test

import (
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of what a person chose: what a device says is kept as it
// came (a size there is none of, a language that is a path, a moment of the
// future); a track's own name, which a file's maker wrote, is kept at any
// length and with anything in it; a choice said late undoes a later one, or
// one choice undoes another; what was cleared comes back; the choices grow
// without end.

func word(s string) *string { return &s }
func so(b bool) *bool       { return &b }

// track is what was chosen for a title, so long ago.
func track(t *testing.T, imdb string, audio, subtitles *domain.WishSaid, secondsAgo int64) domain.TrackChoice {
	t.Helper()
	choice, err := domain.ReadTrackChoice(imdb, audio, subtitles, ago(secondsAgo), noon)
	if err != nil {
		t.Fatal(err)
	}
	return choice
}

// in is a wish for a track of a language.
func in(language string) *domain.WishSaid { return &domain.WishSaid{Language: word(language)} }

// chosenFor is each title tracks are chosen for, with the sound's language.
func chosenFor(choices domain.Choices) string {
	var all []string
	for _, track := range choices.Tracks {
		heard := "-"
		if track.Audio != nil {
			heard = track.Audio.Language
		}
		all = append(all, track.IMDb+" "+heard)
	}
	return strings.Join(all, ", ")
}

func TestAChoiceIsHeldToItsBounds(t *testing.T) {
	far := ago(int64(domain.StandingAgoMost/time.Second) + 1)
	for name, c := range map[string]struct {
		read func() error
		good bool
	}{
		"subtitles of a language": {func() error { _, err := domain.ReadSubtitlesChoice(word("ro"), nil, ago(0), noon); return err }, true},
		"of three letters":        {func() error { _, err := domain.ReadSubtitlesChoice(word("fil"), nil, ago(0), noon); return err }, true},
		"no subtitles":            {func() error { _, err := domain.ReadSubtitlesChoice(nil, so(true), ago(9), noon); return err }, true},
		"a language and none":     {func() error { _, err := domain.ReadSubtitlesChoice(word("ro"), so(true), ago(0), noon); return err }, false},
		"neither":                 {func() error { _, err := domain.ReadSubtitlesChoice(nil, nil, ago(0), noon); return err }, false},
		"off said as not so":      {func() error { _, err := domain.ReadSubtitlesChoice(nil, so(false), ago(0), noon); return err }, false},
		"a language, off not so":  {func() error { _, err := domain.ReadSubtitlesChoice(word("ro"), so(false), ago(0), noon); return err }, false},
		"a language of nothing":   {func() error { _, err := domain.ReadSubtitlesChoice(word(""), nil, ago(0), noon); return err }, false},
		"a language of nothing, and none": {func() error {
			_, err := domain.ReadSubtitlesChoice(word(""), so(true), ago(0), noon)
			return err
		}, false},
		"a language with a region": {func() error {
			_, err := domain.ReadSubtitlesChoice(word("pt-br"), nil, ago(0), noon)
			return err
		}, false},
		"a language in capitals":   {func() error { _, err := domain.ReadSubtitlesChoice(word("RO"), nil, ago(0), noon); return err }, false},
		"a language of one letter": {func() error { _, err := domain.ReadSubtitlesChoice(word("r"), nil, ago(0), noon); return err }, false},
		"a language that is a path": {func() error {
			_, err := domain.ReadSubtitlesChoice(word("../"), nil, ago(0), noon)
			return err
		}, false},
		"subtitles, no word of when": {func() error { _, err := domain.ReadSubtitlesChoice(word("ro"), nil, nil, noon); return err }, false},
		"subtitles, of the future":   {func() error { _, err := domain.ReadSubtitlesChoice(word("ro"), nil, ago(-1), noon); return err }, false},

		"a look":                   {func() error { _, err := domain.ReadLookChoice("large", so(true), ago(0), noon); return err }, true},
		"a look with no box":       {func() error { _, err := domain.ReadLookChoice("small", so(false), ago(0), noon); return err }, true},
		"a size there is none of":  {func() error { _, err := domain.ReadLookChoice("huge", so(false), ago(0), noon); return err }, false},
		"no size":                  {func() error { _, err := domain.ReadLookChoice("", so(false), ago(0), noon); return err }, false},
		"a look, the box not said": {func() error { _, err := domain.ReadLookChoice("large", nil, ago(0), noon); return err }, false},
		"a look, no word of when":  {func() error { _, err := domain.ReadLookChoice("large", so(true), nil, noon); return err }, false},
		"a look, too long ago":     {func() error { _, err := domain.ReadLookChoice("large", so(true), far, noon); return err }, false},

		"intros skipped":           {func() error { _, err := domain.ReadIntrosChoice(so(true), ago(0), noon); return err }, true},
		"intros not skipped":       {func() error { _, err := domain.ReadIntrosChoice(so(false), ago(0), noon); return err }, true},
		"intros, nothing said":     {func() error { _, err := domain.ReadIntrosChoice(nil, ago(0), noon); return err }, false},
		"intros, no word of when":  {func() error { _, err := domain.ReadIntrosChoice(so(true), nil, noon); return err }, false},
		"cleared":                  {func() error { _, err := domain.ReadCleared(ago(3), noon); return err }, true},
		"cleared, no word of when": {func() error { _, err := domain.ReadCleared(nil, noon); return err }, false},
		"cleared in the future":    {func() error { _, err := domain.ReadCleared(ago(-3), noon); return err }, false},
	} {
		if err := c.read(); c.good != (err == nil) || (err != nil && !errors.Is(err, domain.ErrNotAChoice)) {
			t.Errorf("%s: %v", name, err)
		}
	}
	if choice, _ := domain.ReadSubtitlesChoice(nil, so(true), ago(9), noon); !choice.Off || choice.Language != "" || !choice.At.Equal(noon.Add(-9*time.Second)) || choice.Ago(noon) != 9 {
		t.Errorf("no subtitles, as it is read: %+v", choice)
	}
	if choice, _ := domain.ReadLookChoice("large", so(true), ago(0), noon); choice.Size != domain.SubtitlesLarge || !choice.Background || choice.Ago(noon.Add(-time.Minute)) != 0 {
		t.Errorf("a look, as it is read: %+v", choice)
	}
}

func TestATracksWordsAreHeldToTheirBounds(t *testing.T) {
	longest := strings.Repeat("ș", domain.TrackNameMaxCharacters)
	for name, c := range map[string]struct {
		imdb             string
		audio, subtitles *domain.WishSaid
		ago              *int64
		good             bool
	}{
		"the sound of a language":       {"tt0063350", in("en"), nil, ago(0), true},
		"the sound, with all it says":   {"tt0063350", &domain.WishSaid{Language: word("pt-br"), Name: word("Commentary"), Channels: number(6)}, nil, ago(0), true},
		"a language with all its parts": {"tt0063350", in("zh-hans-cn-x1"), nil, ago(0), true},
		"a track that says nothing":     {"tt0063350", &domain.WishSaid{}, nil, ago(0), true},
		"subtitles, forced":             {"tt0063350", nil, &domain.WishSaid{Language: word("en"), Name: word("Signs & Songs"), Forced: so(true)}, ago(0), true},
		"subtitles with the sounds":     {"tt0063350", nil, &domain.WishSaid{Language: word("en"), Sounds: so(true)}, ago(0), true},
		"subtitles chosen away":         {"tt0063350", nil, &domain.WishSaid{Off: so(true)}, ago(0), true},
		"both":                          {"tt0063350", in("ja"), in("en"), ago(0), true},
		"a name as long as one may be":  {"tt0063350", &domain.WishSaid{Name: word(longest)}, nil, ago(0), true},
		"as many channels as may be":    {"tt0063350", &domain.WishSaid{Channels: number(domain.TrackChannelsMost)}, nil, ago(0), true},

		"nothing chosen":               {"tt0063350", nil, nil, ago(0), false},
		"a title by what is no id":     {"A film", in("en"), nil, ago(0), false},
		"a title by nothing":           {"", in("en"), nil, ago(0), false},
		"no word of when":              {"tt0063350", in("en"), nil, nil, false},
		"of the future":                {"tt0063350", in("en"), nil, ago(-1), false},
		"a name one longer":            {"tt0063350", &domain.WishSaid{Name: word(longest + "ș")}, nil, ago(0), false},
		"a name of nothing":            {"tt0063350", &domain.WishSaid{Name: word("")}, nil, ago(0), false},
		"a name with a line break":     {"tt0063350", &domain.WishSaid{Name: word("Commentary\nby its makers")}, nil, ago(0), false},
		"a name with a tab":            {"tt0063350", &domain.WishSaid{Name: word("Commentary\t2")}, nil, ago(0), false},
		"a name with an escape":        {"tt0063350", &domain.WishSaid{Name: word("Commentary\x1b[2J")}, nil, ago(0), false},
		"a name with a control of C1":  {"tt0063350", &domain.WishSaid{Name: word("Commentary\u0085")}, nil, ago(0), false},
		"a name that is no text":       {"tt0063350", &domain.WishSaid{Name: word("Comment\xffary")}, nil, ago(0), false},
		"a subtitle's name too long":   {"tt0063350", nil, &domain.WishSaid{Name: word(longest + "x")}, ago(0), false},
		"a language of nothing":        {"tt0063350", in(""), nil, ago(0), false},
		"a language in capitals":       {"tt0063350", in("EN"), nil, ago(0), false},
		"a language of four letters":   {"tt0063350", in("engl"), nil, ago(0), false},
		"a language with an underline": {"tt0063350", in("pt_br"), nil, ago(0), false},
		"a language with a part more":  {"tt0063350", in("zh-hans-cn-x1-y2"), nil, ago(0), false},
		"a language with a long part":  {"tt0063350", in("en-123456789"), nil, ago(0), false},
		"a language with an empty one": {"tt0063350", in("en-"), nil, ago(0), false},
		"a part in capitals":           {"tt0063350", in("en-US"), nil, ago(0), false},
		"a part that is a path":        {"tt0063350", in("en-../x"), nil, ago(0), false},
		"a language that is a path":    {"tt0063350", in("en/../x"), nil, ago(0), false},
		"no channels":                  {"tt0063350", &domain.WishSaid{Channels: number(0)}, nil, ago(0), false},
		"channels below none":          {"tt0063350", &domain.WishSaid{Channels: number(-2)}, nil, ago(0), false},
		"more channels than may be":    {"tt0063350", &domain.WishSaid{Channels: number(domain.TrackChannelsMost + 1)}, nil, ago(0), false},
		"sound that is forced":         {"tt0063350", &domain.WishSaid{Forced: so(true)}, nil, ago(0), false},
		"sound with the sounds":        {"tt0063350", &domain.WishSaid{Sounds: so(true)}, nil, ago(0), false},
		"sound chosen away":            {"tt0063350", &domain.WishSaid{Off: so(true)}, nil, ago(0), false},
		"subtitles with channels":      {"tt0063350", nil, &domain.WishSaid{Language: word("en"), Channels: number(2)}, ago(0), false},
		"subtitles off, of a language": {"tt0063350", nil, &domain.WishSaid{Off: so(true), Language: word("en")}, ago(0), false},
		"subtitles off, and forced":    {"tt0063350", nil, &domain.WishSaid{Off: so(true), Forced: so(true)}, ago(0), false},
		"subtitles off, with a name":   {"tt0063350", nil, &domain.WishSaid{Off: so(true), Name: word("None")}, ago(0), false},
		"forced said as not so":        {"tt0063350", nil, &domain.WishSaid{Language: word("en"), Forced: so(false)}, ago(0), false},
		"the sounds said as not so":    {"tt0063350", nil, &domain.WishSaid{Language: word("en"), Sounds: so(false)}, ago(0), false},
		"off said as not so":           {"tt0063350", nil, &domain.WishSaid{Language: word("en"), Off: so(false)}, ago(0), false},
		"a good sound, bad subtitles":  {"tt0063350", in("en"), in("EN"), ago(0), false},
	} {
		choice, err := domain.ReadTrackChoice(c.imdb, c.audio, c.subtitles, c.ago, noon)
		if c.good != (err == nil) || (err != nil && !errors.Is(err, domain.ErrNotAChoice)) {
			t.Errorf("%s: %v", name, err)
		}
		if err == nil && (choice.IMDb != c.imdb || (choice.Audio != nil) != (c.audio != nil) || (choice.Subtitles != nil) != (c.subtitles != nil)) {
			t.Errorf("%s: read as %+v", name, choice)
		}
	}
	// It is kept as it came.
	choice := track(t, "tt0063350", &domain.WishSaid{Language: word("pt-br"), Name: word("Comentário"), Channels: number(6)}, &domain.WishSaid{Language: word("en"), Forced: so(true), Sounds: so(true)}, 40)
	if *choice.Audio != (domain.TrackWish{Language: "pt-br", Name: "Comentário", Channels: 6}) || *choice.Subtitles != (domain.TrackWish{Language: "en", Forced: true, Sounds: true}) || choice.Ago(noon) != 40 {
		t.Errorf("as it is read: %+v %+v", *choice.Audio, *choice.Subtitles)
	}
	// And what is read from a file is held the same.
	for name, wish := range map[string]domain.TrackWish{
		"a name too long":      {Name: longest + "x"},
		"a name with a break":  {Name: "a\nb"},
		"a language that is a": {Language: "EN"},
		"channels below none":  {Channels: -1},
		"too many channels":    {Channels: domain.TrackChannelsMost + 1},
	} {
		if _, err := domain.NewTrackChoice("tt0063350", &wish, nil); !errors.Is(err, domain.ErrNotAChoice) {
			t.Errorf("a sound of %s: %v", name, err)
		}
	}
	if _, err := domain.NewTrackChoice("tt0063350", &domain.TrackWish{Off: true}, nil); !errors.Is(err, domain.ErrNotAChoice) {
		t.Errorf("sound chosen away, from a file: %v", err)
	}
	if _, err := domain.NewTrackChoice("tt0063350", nil, &domain.TrackWish{Off: true, Sounds: true}); !errors.Is(err, domain.ErrNotAChoice) {
		t.Errorf("subtitles off and with the sounds, from a file: %v", err)
	}
	if _, err := domain.NewSubtitlesChoice("", false); !errors.Is(err, domain.ErrNotAChoice) {
		t.Errorf("subtitles of no language and not off, from a file: %v", err)
	}
	if _, err := domain.NewSubtitlesChoice("ro", true); !errors.Is(err, domain.ErrNotAChoice) {
		t.Errorf("subtitles of a language and off, from a file: %v", err)
	}
}

func TestTheLaterChoiceStandsEachByItself(t *testing.T) {
	language := func(code string, secondsAgo int64) *domain.SubtitlesChoice {
		choice, err := domain.ReadSubtitlesChoice(word(code), nil, ago(secondsAgo), noon)
		if err != nil {
			t.Fatal(err)
		}
		return &choice
	}
	look := func(size string, secondsAgo int64) *domain.LookChoice {
		choice, err := domain.ReadLookChoice(size, so(false), ago(secondsAgo), noon)
		if err != nil {
			t.Fatal(err)
		}
		return &choice
	}
	intros := func(skip bool, secondsAgo int64) *domain.IntrosChoice {
		choice, err := domain.ReadIntrosChoice(so(skip), ago(secondsAgo), noon)
		if err != nil {
			t.Fatal(err)
		}
		return &choice
	}
	choices, changed := domain.Choices{ID: "3f9a1c0b7d2e4f60"}.Told(domain.ChoicesTold{Subtitles: language("ro", 100), Look: look("large", 100), Intros: intros(true, 100)})
	if !changed || choices.Changes != 3 || choices.Subtitles.Language != "ro" || choices.Look.Size != domain.SubtitlesLarge || !choices.Intros.Skip {
		t.Fatalf("three chosen: %+v", choices)
	}
	// A size chosen later on one device does not undo the language chosen
	// on another, though that was said with an older size.
	choices, changed = choices.Told(domain.ChoicesTold{Look: look("small", 50)})
	if !changed || choices.Look.Size != domain.SubtitlesSmall || choices.Subtitles.Language != "ro" || !choices.Intros.Skip {
		t.Fatalf("a size chosen later: %+v", choices)
	}
	choices, changed = choices.Told(domain.ChoicesTold{Subtitles: language("en", 10), Look: look("medium", 80)})
	if !changed || choices.Subtitles.Language != "en" || choices.Look.Size != domain.SubtitlesSmall {
		t.Fatalf("a language chosen later, with an older size: %+v %+v", choices.Subtitles, choices.Look)
	}
	// What is said late, or twice, changes nothing, and neither does
	// nothing.
	mark := choices.Mark()
	for name, late := range map[string]domain.ChoicesTold{
		"an older language":       {Subtitles: language("de", 11)},
		"the same moment's":       {Subtitles: language("de", 10)},
		"an older size":           {Look: look("large", 51)},
		"an older word of intros": {Intros: intros(false, 100)},
		"nothing":                 {},
	} {
		after, changed := choices.Told(late)
		if changed || after.Mark() != mark || after.Subtitles.Language != "en" || after.Look.Size != domain.SubtitlesSmall || !after.Intros.Skip {
			t.Errorf("%s: changed %v, %+v", name, changed, after)
		}
	}
	if !(domain.ChoicesTold{}).Nothing() || (domain.ChoicesTold{Intros: intros(true, 0)}).Nothing() || (domain.ChoicesTold{Tracks: []domain.TrackChoice{{}}}).Nothing() {
		t.Error("what is said is not told from nothing said")
	}
	// What was told changed nothing of what it was told to.
	first, _ := domain.Choices{}.Told(domain.ChoicesTold{Look: look("large", 100), Tracks: []domain.TrackChoice{track(t, "tt0063350", in("en"), nil, 100)}})
	first.Told(domain.ChoicesTold{Look: look("small", 1), Tracks: []domain.TrackChoice{track(t, "tt0063350", in("ro"), nil, 1), track(t, "tt0025316", in("ro"), nil, 1)}})
	if first.Look.Size != domain.SubtitlesLarge || chosenFor(first) != "tt0063350 en" || first.Changes != 2 {
		t.Errorf("choices that were told more were themselves changed: %+v, %s", first.Look, chosenFor(first))
	}
}

func TestTheLaterTracksOfATitleStandAndWhatIsClearedIsGone(t *testing.T) {
	choices, changed := domain.Choices{ID: "3f9a1c0b7d2e4f60"}.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{
		track(t, "tt0063350", in("en"), nil, 100), track(t, "tt0108778", in("ja"), in("en"), 90),
	}})
	if !changed || chosenFor(choices) != "tt0063350 en, tt0108778 ja" {
		t.Fatalf("two chosen for: %s", chosenFor(choices))
	}
	// Chosen anew later: it stands, and is the last that changed. Said
	// late, or twice, it changes nothing.
	choices, _ = choices.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{track(t, "tt0063350", in("ro"), nil, 50)}})
	if chosenFor(choices) != "tt0108778 ja, tt0063350 ro" {
		t.Fatalf("chosen anew: %s", chosenFor(choices))
	}
	for name, late := range map[string]domain.TrackChoice{
		"an older choice":   track(t, "tt0063350", in("de"), nil, 60),
		"the same moment's": track(t, "tt0063350", in("de"), nil, 50),
	} {
		if after, changed := choices.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{late}}); changed || chosenFor(after) != chosenFor(choices) {
			t.Errorf("%s: %s", name, chosenFor(after))
		}
	}
	// Cleared: every track chosen up to then is gone, the one chosen at
	// that very moment too, and one chosen after it stays.
	cleared := func(secondsAgo int64) *domain.Chosen {
		at, err := domain.ReadCleared(ago(secondsAgo), noon)
		if err != nil {
			t.Fatal(err)
		}
		return &at
	}
	choices, _ = choices.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{track(t, "tt0025316", in("fr"), nil, 20)}})
	after, changed := choices.Told(domain.ChoicesTold{Cleared: cleared(50)})
	if !changed || chosenFor(after) != "tt0025316 fr" || after.Cleared == nil || after.Cleared.Change != after.Changes {
		t.Fatalf("cleared: %s, %+v", chosenFor(after), after.Cleared)
	}
	// A track told as chosen before the clearing is not kept, whoever says
	// it and when; one chosen after it is.
	for name, c := range map[string]struct {
		told domain.TrackChoice
		kept bool
	}{
		"chosen before it":      {track(t, "tt0063350", in("de"), nil, 51), false},
		"chosen at that moment": {track(t, "tt0063350", in("de"), nil, 50), false},
		"chosen after it":       {track(t, "tt0063350", in("de"), nil, 49), true},
	} {
		if next, changed := after.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{c.told}}); changed != c.kept || strings.Contains(chosenFor(next), "tt0063350 de") != c.kept {
			t.Errorf("%s: %s", name, chosenFor(next))
		}
	}
	// With the clearing, in one telling: what was chosen after it is kept.
	both, _ := choices.Told(domain.ChoicesTold{Cleared: cleared(30), Tracks: []domain.TrackChoice{track(t, "tt0108778", in("ko"), nil, 29), track(t, "tt0063350", in("de"), nil, 31)}})
	if chosenFor(both) != "tt0025316 fr, tt0108778 ko" {
		t.Errorf("cleared and told at once: %s", chosenFor(both))
	}
	// An older clearing clears nothing more, and a later one does.
	if again, changed := after.Told(domain.ChoicesTold{Cleared: cleared(60)}); changed || chosenFor(again) != "tt0025316 fr" {
		t.Errorf("an older clearing: changed %v, %s", changed, chosenFor(again))
	}
	if again, changed := after.Told(domain.ChoicesTold{Cleared: cleared(0)}); !changed || len(again.Tracks) != 0 {
		t.Errorf("a later clearing: %s", chosenFor(again))
	}
	// Clearing takes nothing of what else was chosen.
	look, _ := domain.ReadLookChoice("large", so(true), ago(500), noon)
	kept, _ := domain.Choices{}.Told(domain.ChoicesTold{Look: &look, Cleared: cleared(0)})
	if kept.Look == nil || kept.Look.Size != domain.SubtitlesLarge {
		t.Errorf("clearing took how the subtitles are drawn: %+v", kept.Look)
	}
}

func TestTheTracksHaveTheirMostAndAMarkSaysWhatChanged(t *testing.T) {
	// The title chosen for longest ago is told last, and goes all the same.
	var told []domain.TrackChoice
	for i := range domain.TrackChoicesMost {
		told = append(told, track(t, fmt.Sprintf("tt%07d", i+1), in("en"), nil, int64(1000-i)))
	}
	choices, _ := domain.Choices{ID: "3f9a1c0b7d2e4f60"}.Told(domain.ChoicesTold{Tracks: told})
	choices, _ = choices.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{track(t, "tt0009000", in("en"), nil, 5000)}})
	if len(choices.Tracks) != domain.TrackChoicesMost || strings.Contains(chosenFor(choices), "tt0009000") {
		t.Errorf("one more than the most, the oldest: %d", len(choices.Tracks))
	}
	choices, _ = choices.Told(domain.ChoicesTold{Tracks: []domain.TrackChoice{track(t, "tt0009001", in("en"), nil, 0)}})
	if len(choices.Tracks) != domain.TrackChoicesMost || !strings.Contains(chosenFor(choices), "tt0009001") || strings.Contains(chosenFor(choices), "tt0000001 ") {
		t.Errorf("one more than the most, the newest: %d", len(choices.Tracks))
	}
	last := uint64(0)
	for _, track := range choices.Tracks {
		if track.Change <= last || track.Change > choices.Changes {
			t.Fatalf("a track at change %d after one at %d, of %d", track.Change, last, choices.Changes)
		}
		last = track.Change
	}

	if mark := (domain.Choices{}).Mark(); mark != "0" || !domain.IsMark(mark) {
		t.Errorf("the mark of nothing kept: %q", mark)
	}
	if changed, whole := (domain.Choices{}).Since("0"); !whole || !changed.Nothing() {
		t.Errorf("nothing kept: %+v, whole %v", changed, whole)
	}
	look, _ := domain.ReadLookChoice("large", so(true), ago(100), noon)
	intros, _ := domain.ReadIntrosChoice(so(true), ago(100), noon)
	language, _ := domain.ReadSubtitlesChoice(word("ro"), nil, ago(100), noon)
	choices, _ = domain.Choices{ID: "3f9a1c0b7d2e4f60"}.Told(domain.ChoicesTold{Look: &look, Tracks: []domain.TrackChoice{track(t, "tt0063350", in("en"), nil, 100)}})
	first := choices.Mark()
	at, _ := domain.ReadCleared(ago(200), noon)
	choices, _ = choices.Told(domain.ChoicesTold{Subtitles: &language, Intros: &intros, Cleared: &at, Tracks: []domain.TrackChoice{track(t, "tt0108778", in("ja"), nil, 50)}})
	changed, whole := choices.Since(first)
	if whole || changed.Subtitles == nil || changed.Intros == nil || changed.Cleared == nil || changed.Look != nil || len(changed.Tracks) != 1 || changed.Tracks[0].IMDb != "tt0108778" {
		t.Errorf("since the first mark: %+v, whole %v", changed, whole)
	}
	if changed, whole := choices.Since(choices.Mark()); whole || !changed.Nothing() {
		t.Errorf("since its own mark: %+v, whole %v", changed, whole)
	}
	for name, mark := range map[string]string{"none": "", "nothing kept": "0", "of another keeping": "0000000000000000-1", "of a change they have not seen": "3f9a1c0b7d2e4f60-99"} {
		if changed, whole := choices.Since(mark); !whole || changed.Subtitles == nil || changed.Look == nil || changed.Intros == nil || changed.Cleared == nil || len(changed.Tracks) != 2 {
			t.Errorf("%s: %+v, whole %v", name, changed, whole)
		}
	}
}
