package acts_test

import (
	"context"
	"errors"
	"slices"
	"strings"
	"sync"
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// site is the project's site as a test has it: what it answers, the key a
// release is signed with, a clock and what the server wrote to its log.
type site struct {
	internet *doubles.Internet
	signer   *doubles.Signer
	clock    *doubles.Clock

	mu  sync.Mutex
	log []string
}

func aSite() *site {
	return &site{internet: &doubles.Internet{}, signer: doubles.NewSigner(), clock: doubles.NewClock()}
}

func (s *site) logf(format string, args ...any) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.log = append(s.log, strings.TrimSpace(strings.ReplaceAll(format, "%s", args[0].(string))))
}

func (s *site) logged() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return slices.Clone(s.log)
}

// gives has the site answer these bytes with this status.
func (s *site) gives(status int, body []byte) {
	s.internet.Answer = func([]string, string) (domain.Fetched, error) {
		return domain.Fetched{Status: status, Body: body}, nil
	}
}

func (s *site) updates(version string) *acts.Updates {
	return acts.NewUpdates(true, version, s.signer.Keys(), s.internet, s.clock, s.logf)
}

func TestAServerHearsOfANewerVersion(t *testing.T) {
	s := aSite()
	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	updates := s.updates("0.1.0")

	// Not at its start: a little after it.
	updates.Tick(context.Background())
	if state := updates.State(); !state.Asks() || !state.Asked.IsZero() || state.Newer() || len(s.internet.Fetched()) != 0 {
		t.Fatalf("asked as it started: %+v", state)
	}
	s.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	state := updates.State()
	if !state.Newer() || state.Newest.String() != "0.2.0" || state.Why != nil || !state.Heard.Equal(s.clock.Now()) || state.Day.IsZero() {
		t.Fatalf("%+v", state)
	}
	// One address of one host, and nothing else.
	asked := s.internet.Fetched()
	if len(asked) != 1 || asked[0].Address != "https://ecran.live/releases/newest.txt" || !slices.Equal(asked[0].Approved, []string{"ecran.live"}) {
		t.Fatalf("%+v", asked)
	}
	if log := s.logged(); len(log) != 1 || log[0] != "version 0.2.0 of the server is out; this one is 0.1.0" {
		t.Fatalf("%q", log)
	}

	// Once a day, and the log says it once.
	s.clock.Advance(domain.UpdatesEvery - 1)
	updates.Tick(context.Background())
	if len(s.internet.Fetched()) != 1 {
		t.Fatal("asked again within the day")
	}
	s.clock.Advance(1)
	updates.Tick(context.Background())
	if len(s.internet.Fetched()) != 2 || len(s.logged()) != 1 {
		t.Fatalf("%d asks, the log %q", len(s.internet.Fetched()), s.logged())
	}
}

func TestTheNewestVersionBeingItsOwnIsNoNews(t *testing.T) {
	for _, theirs := range []string{"0.2.0", "0.1.9"} {
		s := aSite()
		s.gives(200, s.signer.Newest(domain.ReleaseNamespace, theirs))
		updates := s.updates("0.2.0")
		s.clock.Advance(domain.UpdatesFirst)
		updates.Tick(context.Background())
		if state := updates.State(); state.Newer() || state.Why != nil || state.Heard.IsZero() || len(s.logged()) != 0 {
			t.Fatalf("%s: %+v, the log %q", theirs, state, s.logged())
		}
	}
}

// What is not signed by a key the server was built with says nothing: not a
// newer version, and nothing of it is read as a list.
func TestOnlyASignedListIsHeld(t *testing.T) {
	s := aSite()
	other := doubles.NewSigner()
	list := doubles.ReleaseList("0.2.0")
	signature := s.signer.Sign(domain.ReleaseNamespace, list)
	cases := map[string][]byte{
		"a list alone":                       list,
		"another key's signature":            other.Newest(domain.ReleaseNamespace, "0.2.0"),
		"a signature made for another use":   s.signer.Newest("ecran-plugin", "0.2.0"),
		"the list changed after it was made": append(doubles.ReleaseList("0.3.0"), signature...),
		"a page that says not found":         []byte("<html>Not found</html>\n"),
		"nothing":                            nil,
	}
	for name, body := range cases {
		s.gives(200, body)
		updates := s.updates("0.1.0")
		s.clock.Advance(domain.UpdatesFirst)
		updates.Tick(context.Background())
		if state := updates.State(); state.Newer() || !errors.Is(state.Why, domain.ErrUpdatesNotSigned) || !state.Heard.IsZero() || state.Asked.IsZero() || !state.Newest.IsNone() {
			t.Errorf("%s: %+v", name, state)
		}
	}
	// Signed, and no list: said as that.
	notAList := []byte("version 9.9.9\n")
	s.gives(200, append(notAList, s.signer.Sign(domain.ReleaseNamespace, notAList)...))
	updates := s.updates("0.1.0")
	s.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	if state := updates.State(); state.Newer() || !errors.Is(state.Why, domain.ErrNotARelease) {
		t.Fatalf("%+v", state)
	}
}

func TestAnAnswerThatIsNoListSaysWhy(t *testing.T) {
	s := aSite()
	good := s.signer.Newest(domain.ReleaseNamespace, "0.2.0")
	updates := s.updates("0.1.0")
	s.clock.Advance(domain.UpdatesFirst)

	// The site is not reached: the fetch's own sentence, and again within
	// the hour, not the day.
	updates.Tick(context.Background())
	if state := updates.State(); !errors.Is(state.Why, domain.ErrFetchSilent) || state.Newer() {
		t.Fatalf("%+v", state)
	}
	s.clock.Advance(domain.UpdatesAgain - 1)
	updates.Tick(context.Background())
	if len(s.internet.Fetched()) != 1 {
		t.Fatal("asked again within the hour")
	}
	s.clock.Advance(1)

	// A status that is not 200, whatever comes with it: a good list too.
	s.gives(404, good)
	updates.Tick(context.Background())
	if state := updates.State(); !errors.Is(state.Why, domain.ErrUpdatesNone) || state.Newer() {
		t.Fatalf("%+v", state)
	}
	s.clock.Advance(domain.UpdatesAgain)

	// More than is looked at, a good list at its head.
	s.gives(200, append(slices.Clone(good), make([]byte, domain.UpdatesMost)...))
	updates.Tick(context.Background())
	if state := updates.State(); !errors.Is(state.Why, domain.ErrUpdatesTooLarge) || state.Newer() {
		t.Fatalf("%+v", state)
	}
	s.clock.Advance(domain.UpdatesAgain)

	// Each failure is one line of the log, and the same one again is none.
	if log := s.logged(); len(log) != 3 || !strings.Contains(log[0], "could not learn whether a newer version is out") {
		t.Fatalf("%q", log)
	}
	updates.Tick(context.Background())
	if log := s.logged(); len(log) != 3 {
		t.Fatalf("the same failure written again: %q", log)
	}
	s.clock.Advance(domain.UpdatesAgain)

	// Then it is answered: why is gone.
	s.gives(200, good)
	updates.Tick(context.Background())
	if state := updates.State(); state.Why != nil || !state.Newer() {
		t.Fatalf("%+v", state)
	}
}

// The site does not take back what it said: a list of an older version
// than one that was held is not taken.
func TestAnOlderListIsNotTaken(t *testing.T) {
	s := aSite()
	updates := s.updates("0.1.0")
	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "0.3.0"))
	s.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	heard := updates.State().Heard

	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	s.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	state := updates.State()
	if state.Newest.String() != "0.3.0" || !errors.Is(state.Why, domain.ErrUpdatesOlder) || !state.Heard.Equal(heard) || !state.Newer() {
		t.Fatalf("%+v", state)
	}
	// The same version again is no older one.
	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "0.3.0"))
	s.clock.Advance(domain.UpdatesAgain)
	updates.Tick(context.Background())
	if state := updates.State(); state.Why != nil || state.Heard.Equal(heard) {
		t.Fatalf("%+v", state)
	}
}

// A server asks only where it could make something of the answer, and never
// where whoever started it said not to.
func TestWhoAsksNobody(t *testing.T) {
	s := aSite()
	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "9.0.0"))
	cases := map[string]*acts.Updates{
		"switched off":             acts.NewUpdates(false, "0.1.0", s.signer.Keys(), s.internet, s.clock, s.logf),
		"built from the source":    acts.NewUpdates(true, "0.0.0", s.signer.Keys(), s.internet, s.clock, s.logf),
		"a version that is none":   acts.NewUpdates(true, "today's", s.signer.Keys(), s.internet, s.clock, s.logf),
		"built with no key":        acts.NewUpdates(true, "0.1.0", nil, s.internet, s.clock, s.logf),
		"switched off, and no key": acts.NewUpdates(false, "0.0.0", nil, s.internet, s.clock, s.logf),
	}
	s.clock.Advance(domain.UpdatesEvery)
	for name, updates := range cases {
		updates.Tick(context.Background())
		if state := updates.State(); updates.Asks() || state.Newer() || !state.Asked.IsZero() {
			t.Errorf("%s: %+v", name, state)
		}
	}
	if asked := s.internet.Fetched(); len(asked) != 0 {
		t.Fatalf("asked: %+v", asked)
	}
	if state := cases["switched off"].State(); !state.Off || state.NoRelease {
		t.Fatalf("%+v", state)
	}
	if state := cases["built with no key"].State(); state.Off || !state.NoRelease {
		t.Fatalf("%+v", state)
	}
}

// An ask that the server's end cut short has learnt nothing, and says so.
func TestAnAskCutByTheServersEnd(t *testing.T) {
	s := aSite()
	ended, end := context.WithCancel(context.Background())
	s.internet.Answer = func([]string, string) (domain.Fetched, error) {
		end()
		return domain.Fetched{}, domain.ErrFetchSlow
	}
	updates := s.updates("0.1.0")
	s.clock.Advance(domain.UpdatesFirst)
	updates.Tick(ended)
	if state := updates.State(); !state.Asked.IsZero() || state.Why != nil || len(s.logged()) != 0 {
		t.Fatalf("%+v, the log %q", state, s.logged())
	}
}

func TestTheOwnersPageIsToldOfANewerVersion(t *testing.T) {
	b, token := owned(t)
	s := aSite()
	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	server := acts.NewServer(b.owner, b.records, b.clock, "", "")
	// A server nothing asks for says that it asks nobody.
	if state, err := server.State(token); err != nil || state.Updates.Asks() || state.Updates.Newer() {
		t.Fatalf("%+v %v", state.Updates, err)
	}
	updates := s.updates("0.1.0")
	server.ToldBy(updates)
	s.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	state, err := server.State(token)
	if err != nil || !state.Updates.Newer() || state.Updates.Newest.String() != "0.2.0" || state.Updates.Own.String() != "0.1.0" {
		t.Fatalf("%+v %v", state.Updates, err)
	}
	if state, err := server.State("no sign-in"); !errors.Is(err, domain.ErrNotSignedIn) || state.Updates.Newer() {
		t.Fatalf("without a sign-in: %+v %v", state.Updates, err)
	}
}
