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

const (
	stableAt = "https://updates.ecran.live/stable.txt"
	betaAt   = "https://updates.ecran.live/beta.txt"
)

// feed is the update feed as a test has it: what it answers at each of its
// two addresses, the key a release is signed with, a clock, the server's
// records and what the server wrote to its log.
type feed struct {
	internet *doubles.Internet
	signer   *doubles.Signer
	clock    *doubles.Clock
	records  *doubles.Records

	mu      sync.Mutex
	log     []string
	answers map[string]domain.Fetched
}

// aFeed is a feed that has no release of either kind yet.
func aFeed() *feed {
	f := &feed{internet: &doubles.Internet{}, signer: doubles.NewSigner(), clock: doubles.NewClock(), records: &doubles.Records{}, answers: map[string]domain.Fetched{}}
	f.internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		f.mu.Lock()
		defer f.mu.Unlock()
		if answer, has := f.answers[address]; has {
			return answer, nil
		}
		return domain.Fetched{Status: 404, Body: []byte("not found\n")}, nil
	}
	return f
}

func (f *feed) logf(format string, args ...any) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.log = append(f.log, strings.TrimSpace(strings.ReplaceAll(format, "%s", args[0].(string))))
}

func (f *feed) logged() []string {
	f.mu.Lock()
	defer f.mu.Unlock()
	return slices.Clone(f.log)
}

// gives has the feed answer these bytes with this status where the newest
// stable release's list is asked for.
func (f *feed) gives(status int, body []byte) { f.givesAt(stableAt, status, body) }

func (f *feed) givesAt(address string, status int, body []byte) {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.answers[address] = domain.Fetched{Status: status, Body: body}
}

// has is the feed with these two newest lists, each with its lowest safe
// version; an empty version is none of the kind.
func (f *feed) has(stable, stableSafe, beta, betaSafe string) {
	for address, list := range map[string][2]string{stableAt: {stable, stableSafe}, betaAt: {beta, betaSafe}} {
		if list[0] == "" {
			f.mu.Lock()
			delete(f.answers, address)
			f.mu.Unlock()
			continue
		}
		f.givesAt(address, 200, f.signer.NewestSafe(domain.ReleaseNamespace, list[0], list[1]))
	}
}

func (f *feed) updates(version string) *acts.Updates {
	return acts.NewUpdates(true, version, f.signer.Keys(), f.records, f.internet, f.clock, f.logf)
}

// asked are the addresses the feed was asked at, in order.
func (f *feed) asked() []string {
	var at []string
	for _, fetch := range f.internet.Fetched() {
		at = append(at, fetch.Address)
	}
	return at
}

func TestAServerHearsOfANewerVersion(t *testing.T) {
	s := aFeed()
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
	// One address of one host, and nothing else: a server that runs a
	// stable release and follows them asks for no beta's list.
	asked := s.internet.Fetched()
	if len(asked) != 1 || asked[0].Address != stableAt || !slices.Equal(asked[0].Approved, []string{"updates.ecran.live"}) {
		t.Fatalf("%+v", asked)
	}
	if !slices.Equal(state.Given, []domain.ReleaseVersion{state.Newest}) || state.Asking {
		t.Fatalf("%+v", state)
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
		s := aFeed()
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
	s := aFeed()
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
	s := aFeed()
	good := s.signer.Newest(domain.ReleaseNamespace, "0.2.0")
	updates := s.updates("0.1.0")
	s.clock.Advance(domain.UpdatesFirst)

	// The feed is not reached: the fetch's own sentence, and again within
	// the hour, not the day.
	answers := s.internet.Answer
	s.internet.Answer = nil
	updates.Tick(context.Background())
	s.internet.Answer = answers
	if state := updates.State(); !errors.Is(state.Why, domain.ErrFetchSilent) || state.Newer() {
		t.Fatalf("%+v", state)
	}
	s.clock.Advance(domain.UpdatesAgain - 1)
	updates.Tick(context.Background())
	if len(s.internet.Fetched()) != 1 {
		t.Fatal("asked again within the hour")
	}
	s.clock.Advance(1)

	// A status that is neither 200 nor "none here", whatever comes with it:
	// a good list too.
	s.gives(500, good)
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

// The feed does not take back what it said: a list of an older version
// than one that was held is not taken.
func TestAnOlderListIsNotTaken(t *testing.T) {
	s := aFeed()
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
	s := aFeed()
	s.gives(200, s.signer.Newest(domain.ReleaseNamespace, "9.0.0"))
	cases := map[string]*acts.Updates{
		"switched off":             acts.NewUpdates(false, "0.1.0", s.signer.Keys(), s.records, s.internet, s.clock, s.logf),
		"built from the source":    acts.NewUpdates(true, "0.0.0", s.signer.Keys(), s.records, s.internet, s.clock, s.logf),
		"a version that is none":   acts.NewUpdates(true, "today's", s.signer.Keys(), s.records, s.internet, s.clock, s.logf),
		"built with no key":        acts.NewUpdates(true, "0.1.0", nil, s.records, s.internet, s.clock, s.logf),
		"switched off, and no key": acts.NewUpdates(false, "0.0.0", nil, s.records, s.internet, s.clock, s.logf),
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
	s := aFeed()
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
	s := aFeed()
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

// first is a server's first ask: a little after its start.
func first(f *feed, updates *acts.Updates) domain.Updates {
	f.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	return updates.State()
}

// Who follows the stable releases asks for the newest of them alone; who
// follows the betas, or runs one, asks for both.
func TestWhoAsksForTheNewestBeta(t *testing.T) {
	for name, c := range map[string]struct {
		own, channel string
		asked        []string
	}{
		"a stable one, on stable":      {"0.2.0", "stable", []string{stableAt}},
		"a stable one, on beta":        {"0.2.0", "beta", []string{stableAt, betaAt}},
		"a beta, on beta":              {"0.3.0-beta.1", "beta", []string{stableAt, betaAt}},
		"a beta, gone back to stable":  {"0.3.0-beta.1", "stable", []string{stableAt, betaAt}},
		"a beta, nothing chosen":       {"0.3.0-beta.1", "", []string{stableAt, betaAt}},
		"a stable one, nothing chosen": {"0.2.0", "", []string{stableAt}},
	} {
		f := aFeed()
		f.has("0.2.1", "0.0.1", "0.3.0-beta.2", "0.0.1")
		if c.channel != "" {
			f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.UpdateChannel(c.channel)}, f.clock.Now())
		}
		updates := f.updates(c.own)
		if state := first(f, updates); !slices.Equal(f.asked(), c.asked) || state.Why != nil || len(state.Given) != len(c.asked) {
			t.Errorf("%s: asked %v, %+v", name, f.asked(), state)
		}
	}
}

// Until its owner chooses, a server follows the kind of release it is
// itself, and hears of every one.
func TestAServerFollowsItsOwnKindUntilItsOwnerChooses(t *testing.T) {
	f := aFeed()
	for own, channel := range map[string]domain.UpdateChannel{"0.1.0": domain.ChannelStable, "0.1.0-beta.1": domain.ChannelBeta} {
		if state := f.updates(own).State(); state.Channel != channel || state.Check != domain.CheckAll || state.Chosen {
			t.Errorf("%s: %+v", own, state)
		}
	}
	f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckSecurity, Channel: domain.ChannelStable}, f.clock.Now())
	if state := f.updates("0.1.0-beta.1").State(); state.Channel != domain.ChannelStable || state.Check != domain.CheckSecurity || !state.Chosen {
		t.Errorf("chosen: %+v", state)
	}
}

// A stable release overtakes a beta by what the server makes of the two
// lists: nobody copies one into the other's place.
func TestAStableReleaseOvertakesABeta(t *testing.T) {
	f := aFeed()
	f.has("0.2.0", "0.0.1", "0.3.0-beta.2", "0.0.1")
	updates := f.updates("0.3.0-beta.1")
	if state := first(f, updates); state.Newest.String() != "0.3.0-beta.2" || !state.Newer() {
		t.Fatalf("%+v", state)
	}
	f.has("0.3.0", "0.0.1", "0.3.0-beta.2", "0.0.1")
	f.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	if state := updates.State(); state.Newest.String() != "0.3.0" || !state.Newer() || state.Why != nil {
		t.Fatalf("%+v", state)
	}
	if log := f.logged(); len(log) != 2 || log[1] != "version 0.3.0 of the server is out; this one is 0.3.0-beta.1" {
		t.Fatalf("%q", log)
	}
}

// Both kinds are signed by the same keys: a list is taken only at the
// address of its own kind, or a beta is told to who follows none.
func TestAListIsTakenOnlyAtTheAddressOfItsKind(t *testing.T) {
	f := aFeed()
	f.givesAt(stableAt, 200, f.signer.Newest(domain.ReleaseNamespace, "0.3.0-beta.2"))
	updates := f.updates("0.2.0")
	if state := first(f, updates); state.Newer() || !errors.Is(state.Why, domain.ErrUpdatesOtherKind) || !state.Newest.IsNone() || len(state.Given) != 0 {
		t.Fatalf("a beta's list where the stable one's is asked for: %+v", state)
	}
	f = aFeed()
	f.givesAt(betaAt, 200, f.signer.Newest(domain.ReleaseNamespace, "0.9.0"))
	updates = f.updates("0.3.0-beta.1")
	if state := first(f, updates); state.Newer() || !errors.Is(state.Why, domain.ErrUpdatesOtherKind) || !state.Newest.IsNone() {
		t.Fatalf("a stable one's list where the beta's is asked for: %+v", state)
	}
}

// A feed that has no release of a kind yet says so, and that is no failure:
// the server asks again in a day. One that had a list and has none now took
// back what it said.
func TestNoReleaseOfAKindYetIsNoFailure(t *testing.T) {
	f := aFeed()
	f.has("", "", "0.1.0-beta.2", "0.0.1")
	updates := f.updates("0.1.0-beta.1")
	state := first(f, updates)
	if state.Why != nil || state.Heard.IsZero() || state.Newest.String() != "0.1.0-beta.2" || len(state.Given) != 1 {
		t.Fatalf("%+v", state)
	}
	f.clock.Advance(domain.UpdatesEvery - 1)
	updates.Tick(context.Background())
	if len(f.asked()) != 2 {
		t.Fatalf("asked again within the day: %v", f.asked())
	}
	// Neither kind: nothing to tell, and nothing amiss.
	none := aFeed()
	if state := first(none, none.updates("0.1.0-beta.1")); state.Why != nil || state.Heard.IsZero() || state.Tells() || len(state.Given) != 0 {
		t.Fatalf("%+v", state)
	}
	// A list that was held, and is not there now.
	f.has("", "", "", "")
	f.clock.Advance(1)
	updates.Tick(context.Background())
	if state := updates.State(); !errors.Is(state.Why, domain.ErrUpdatesNone) || state.Newest.String() != "0.1.0-beta.2" || !state.Newer() {
		t.Fatalf("%+v", state)
	}
}

// A server below the lowest safe version of the kind it runs says so, in a
// line of its own, whatever its owner chose but to hear nothing; and one
// that hears of security fixes alone hears of no other release.
func TestAServerBelowTheLowestSafeVersionSaysSo(t *testing.T) {
	f := aFeed()
	f.has("0.2.1", "0.2.1", "", "")
	updates := f.updates("0.2.0")
	if state := first(f, updates); !state.Unsafe() || state.Mends.String() != "0.2.1" || !state.Tells() {
		t.Fatalf("%+v", state)
	}
	if log := f.logged(); len(log) != 1 || log[0] != "version 0.2.1 of the server is out, a security fix; this one is 0.2.0" {
		t.Fatalf("%q", log)
	}

	// Security fixes alone: a newer release that mends nothing of this one
	// is neither told nor written.
	f = aFeed()
	f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckSecurity, Channel: domain.ChannelStable}, f.clock.Now())
	f.has("0.2.2", "0.2.0", "", "")
	updates = f.updates("0.2.0")
	if state := first(f, updates); state.Unsafe() || state.Tells() || !state.Newer() || len(f.logged()) != 0 {
		t.Fatalf("%+v, the log %q", state, f.logged())
	}
	// And then one that does.
	f.has("0.2.3", "0.2.3", "", "")
	f.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	if state := updates.State(); !state.Unsafe() || !state.Tells() || state.Told().String() != "0.2.3" || len(f.logged()) != 1 {
		t.Fatalf("%+v, the log %q", state, f.logged())
	}

	// A fault that was only ever in a beta is not a stable release's own,
	// though its owner follows the betas.
	f = aFeed()
	f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelBeta}, f.clock.Now())
	f.has("0.2.1", "0.2.1", "0.3.0-beta.2", "0.3.0-beta.2")
	if state := first(f, f.updates("0.2.1")); state.Unsafe() || !state.Tells() || state.Told().String() != "0.3.0-beta.2" {
		t.Fatalf("%+v", state)
	}
	// And is a beta's that has it.
	f = aFeed()
	f.has("0.2.1", "0.2.1", "0.3.0-beta.2", "0.3.0-beta.2")
	if state := first(f, f.updates("0.3.0-beta.1")); !state.Unsafe() || state.Mends.String() != "0.3.0-beta.2" {
		t.Fatalf("%+v", state)
	}
}

// What a server held is kept: after a start it tells what it told before,
// without an ask, and takes no older list in a held one's place.
func TestWhatWasHeldIsKeptOverAStart(t *testing.T) {
	f := aFeed()
	f.has("0.2.1", "0.2.1", "", "")
	if state := first(f, f.updates("0.2.0")); !state.Unsafe() {
		t.Fatalf("%+v", state)
	}
	if stable, beta := f.records.UpdatesHeld(); stable.Version.String() != "0.2.1" || stable.Safe.String() != "0.2.1" || stable.Day.IsZero() || !beta.IsNone() {
		t.Fatalf("kept: %+v %+v", stable, beta)
	}
	// Started again: told before anybody is asked.
	before := len(f.asked())
	again := f.updates("0.2.0")
	if state := again.State(); !state.Unsafe() || state.Mends.String() != "0.2.1" || !state.Asked.IsZero() || len(f.asked()) != before {
		t.Fatalf("after a start: %+v", state)
	}
	// And an older list, signed as it was, is not taken.
	f.has("0.2.0", "0.0.1", "", "")
	if state := first(f, again); !errors.Is(state.Why, domain.ErrUpdatesOlder) || state.Newest.String() != "0.2.1" || !state.Unsafe() {
		t.Fatalf("an older list after a start: %+v", state)
	}
	// The same list again writes nothing anew: what is kept is the same.
	f.has("0.2.1", "0.2.1", "", "")
	f.clock.Advance(domain.UpdatesAgain)
	again.Tick(context.Background())
	if state := again.State(); state.Why != nil {
		t.Fatalf("%+v", state)
	}
	// The server that was updated is no longer below it.
	if state := f.updates("0.2.1").State(); state.Unsafe() || state.Newer() {
		t.Fatalf("the newer server: %+v", state)
	}
}

// The owner chooses what to be told of and which releases to follow: kept,
// and a channel that changed has the feed asked by itself, not sooner than
// two asks may be.
func TestTheOwnerChoosesWhatToBeToldOf(t *testing.T) {
	f := aFeed()
	f.has("0.2.0", "0.0.1", "0.3.0-beta.2", "0.0.1")
	updates := f.updates("0.2.0")
	if state := first(f, updates); state.Newer() || len(f.asked()) != 1 {
		t.Fatalf("%+v", state)
	}
	for _, words := range [][2]string{{"", ""}, {"all", ""}, {"", "beta"}, {"everything", "beta"}, {"all", "nightly"}, {"off", "Beta"}} {
		if err := updates.Choose(words[0], words[1], "", ""); !errors.Is(err, domain.ErrNotAnUpdateChoice) {
			t.Errorf("chosen %q: %v", words, err)
		}
	}
	if _, chosen := f.records.UpdateChoice(); chosen {
		t.Fatal("a choice that is none was kept")
	}
	// The betas: kept, and the beta's list is asked for by itself, once two
	// asks may be.
	if err := updates.Choose("all", "beta", "", ""); err != nil {
		t.Fatal(err)
	}
	if choice, chosen := f.records.UpdateChoice(); !chosen || choice != (domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelBeta}) {
		t.Fatalf("kept: %+v %v", choice, chosen)
	}
	if state := updates.State(); state.Channel != domain.ChannelBeta || !state.Chosen || !state.Asking {
		t.Fatalf("%+v", state)
	}
	updates.Tick(context.Background())
	if len(f.asked()) != 1 {
		t.Fatalf("asked again at once, within the least time between two asks: %v", f.asked())
	}
	f.clock.Advance(domain.UpdatesApart)
	updates.Tick(context.Background())
	if state := updates.State(); !slices.Equal(f.asked(), []string{stableAt, stableAt, betaAt}) || state.Newest.String() != "0.3.0-beta.2" || !state.Newer() || state.Asking {
		t.Fatalf("asked %v, %+v", f.asked(), state)
	}
	// Back to the stable ones: what is told is so at once, from what is
	// held.
	if err := updates.Choose("all", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	if state := updates.State(); state.Newer() || state.Newest.String() != "0.2.0" {
		t.Fatalf("%+v", state)
	}
	// Nothing: nobody is asked, a day later either; and then again.
	if err := updates.Choose("off", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	asked := len(f.asked())
	f.clock.Advance(2 * domain.UpdatesEvery)
	updates.Tick(context.Background())
	updates.AskNow()
	updates.Tick(context.Background())
	if state := updates.State(); state.Asks() || len(f.asked()) != asked || state.Tells() {
		t.Fatalf("asked %v, %+v", f.asked()[asked:], state)
	}
	if err := updates.Choose("security", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	updates.Tick(context.Background())
	if len(f.asked()) != asked+1 {
		t.Fatalf("turned on again and not asked: %v", f.asked()[asked:])
	}

	// Where whoever started the server switched the asking off, or the
	// server is no release, nothing is chosen and nothing kept.
	ruled := aFeed()
	for name, c := range map[string]struct {
		updates *acts.Updates
		want    error
	}{
		"switched off": {acts.NewUpdates(false, "0.2.0", ruled.signer.Keys(), ruled.records, ruled.internet, ruled.clock, nil), domain.ErrUpdatesRuled},
		"no release":   {acts.NewUpdates(true, "0.0.0", ruled.signer.Keys(), ruled.records, ruled.internet, ruled.clock, nil), domain.ErrUpdatesNoRelease},
	} {
		if err := c.updates.Choose("all", "beta", "", ""); !errors.Is(err, c.want) {
			t.Errorf("%s: %v", name, err)
		}
		c.updates.AskNow()
		ruled.clock.Advance(domain.UpdatesEvery)
		c.updates.Tick(context.Background())
	}
	if _, chosen := ruled.records.UpdateChoice(); chosen || len(ruled.asked()) != 0 {
		t.Fatalf("kept or asked: %v", ruled.asked())
	}
}

// The owner's press has the feed asked now, and a press within the least
// time between two asks asks nobody.
func TestAskNowIsNotMoreOftenThanTwoAsksMayBe(t *testing.T) {
	f := aFeed()
	f.has("0.2.0", "0.0.1", "", "")
	updates := f.updates("0.2.0")
	// Before the server's own first ask: at once.
	updates.AskNow()
	select {
	case <-updates.Wake():
	default:
		t.Fatal("the press did not wake the server's clock")
	}
	if !updates.State().Asking {
		t.Fatal("the page is not told that an ask is on its way")
	}
	updates.Tick(context.Background())
	if state := updates.State(); len(f.asked()) != 1 || state.Asking || state.Asked.IsZero() {
		t.Fatalf("asked %v, %+v", f.asked(), state)
	}
	// Pressed again and again within the minute: nobody is asked, and
	// nothing waits to be.
	for range 50 {
		updates.AskNow()
		updates.Tick(context.Background())
	}
	f.clock.Advance(domain.UpdatesApart - 1)
	updates.AskNow()
	updates.Tick(context.Background())
	if state := updates.State(); len(f.asked()) != 1 || state.Asking {
		t.Fatalf("asked %v within the least time, %+v", f.asked(), state)
	}
	f.clock.Advance(1)
	updates.Tick(context.Background())
	if len(f.asked()) != 1 {
		t.Fatalf("a press that asked nobody was kept for later: %v", f.asked())
	}
	updates.AskNow()
	updates.Tick(context.Background())
	if len(f.asked()) != 2 {
		t.Fatalf("a press after the least time asked nobody: %v", f.asked())
	}
}

// Choosing and asking are the signed-in owner's.
func TestTheUpdatesAreTheSignedInOwnersToChoose(t *testing.T) {
	b, token := owned(t)
	f := aFeed()
	f.has("0.2.0", "0.0.1", "", "")
	server := acts.NewServer(b.owner, b.records, b.clock, "", "")
	if err := server.ChooseUpdates(token, "all", "beta", "", ""); !errors.Is(err, domain.ErrUpdatesNoRelease) {
		t.Fatalf("a server nothing asks for: %v", err)
	}
	updates := f.updates("0.2.0")
	server.ToldBy(updates)
	if err := server.ChooseUpdates("no sign-in", "all", "beta", "", ""); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	if err := server.AskForUpdates("no sign-in"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	if state := updates.State(); state.Chosen || state.Asking {
		t.Fatalf("%+v", state)
	}
	if err := server.ChooseUpdates(token, "security", "beta", "", ""); err != nil {
		t.Fatal(err)
	}
	if err := server.AskForUpdates(token); err != nil {
		t.Fatal(err)
	}
	if state, err := server.State(token); err != nil || state.Updates.Check != domain.CheckSecurity || state.Updates.Channel != domain.ChannelBeta || !state.Updates.Asking {
		t.Fatalf("%+v %v", state.Updates, err)
	}
}
