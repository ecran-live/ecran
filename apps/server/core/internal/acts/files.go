package acts

import (
	"context"
	"errors"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Files are the acts on the file plugins: the owner's, which read a pasted
// file, approve it, try it and take it out; the server's own clock, which
// asks each file for its rows; and what a device is shown of them.
//
// A file is somebody else's code, written by a person or by an assistant on
// a person's word. Nothing of it is run before the owner approved it: its
// head is read as text, and the owner is shown the hosts it wants to fetch
// from. Approving widens the server, so it takes the password. From then on
// the file is run in a box and asked for its rows, at the owner's word, a
// little after each start and every few hours; what it last answered is held
// in memory, and a device is answered from that. A device's question starts
// no file.
type Files struct {
	// on is whether whoever runs the server lets it take file plugins.
	on       bool
	owner    *Owner
	records  domain.FileRecords
	plugins  domain.PluginRecords
	named    []domain.NamedPlugin
	reader   domain.FileReader
	box      domain.Box
	internet domain.Internet
	clock    domain.Clock
	// report is told what went wrong with a file: the server's own words,
	// never the file's.
	report func(format string, args ...any)

	// reading lets one answer be read at a time: an answer is read whole
	// before it is held to its bounds, and while it is read it takes many
	// times its megabyte of the server's own memory, outside every box.
	reading sync.Mutex

	mu      sync.Mutex
	started time.Time
	asked   map[string]*fileAsked
}

// fileAsked is what is held of one file between two asks.
type fileAsked struct {
	// asking lets one ask of a file run at a time: whoever put into it asks,
	// and takes out of it after.
	asking chan struct{}
	FileAsked
}

// FileAsked is what came of asking a file: the rows it last answered, and
// what went wrong the last time, while it has not answered since.
type FileAsked struct {
	// Hash is the text these are of: another text of the same name begins
	// with nothing.
	Hash string
	// Rows are the rows of its last good answer, and At when it gave them;
	// zero where it never answered.
	Rows []domain.Row
	At   time.Time
	// Why is what went wrong the last time it was asked, and WhyAt when; nil
	// once it answered again.
	Why   error
	WhyAt time.Time
	// Said is what the file itself said as it failed, where it said
	// anything: somebody else's text of several lines, for the owner alone.
	Said string
	// Left is what was left out of what it last answered, as the answer was
	// read: of the rows that are shown, or of an answer that was none.
	Left []domain.LeftOut
	// Failures is how many asks in a row went wrong, and Next when it is
	// asked again by the server's own clock.
	Failures int
	Next     time.Time
}

// NewFiles puts the acts together. on is the operator's switch: with it off
// no file is taken, none is asked and none's rows are shown; what is kept
// stays kept. named are the service plugins the operator named: a file does
// not take the name of one.
func NewFiles(on bool, owner *Owner, records domain.FileRecords, plugins domain.PluginRecords, named []domain.NamedPlugin,
	reader domain.FileReader, box domain.Box, internet domain.Internet, clock domain.Clock, report func(format string, args ...any)) *Files {
	return &Files{on: on, owner: owner, records: records, plugins: plugins, named: slices.Clone(named), reader: reader, box: box,
		internet: internet, clock: clock, report: report, started: clock.Now(), asked: map[string]*fileAsked{}}
}

// On says whether the server takes file plugins.
func (f *Files) On() bool { return f != nil && f.on }

// FileState is one file plugin as the owner's page lists it.
type FileState struct {
	domain.FilePlugin
	// Asked is what came of asking it, since the server started.
	Asked FileAsked
	// Shadowed: a service plugin of the server has its name now, so it is
	// neither asked nor shown until it is taken out.
	Shadowed bool
}

// All are the file plugins that are kept, the first approved first.
func (f *Files) All(token string) ([]FileState, error) {
	if err := f.owner.SignedIn(token); err != nil {
		return nil, err
	}
	var states []FileState
	for _, file := range f.records.Files() {
		states = append(states, FileState{FilePlugin: file, Asked: f.lastAsked(file), Shadowed: f.taken(file.Name)})
	}
	return states, nil
}

// FileShown is a pasted file as the owner is shown it before approving: what
// its head says, and which text it is.
type FileShown struct {
	domain.Manifest
	// Text is the file's text as it will be kept, and Hash says which it is.
	Text string
	Hash string
	// Replaces is the file plugin of the same name that is kept now, or nil.
	Replaces *domain.FilePlugin
	// Fresh are the hosts of this text that the kept one was not approved
	// for: a mended file that asks one site more says so here.
	Fresh []string
}

// Read reads a pasted file's head, for the owner to be shown. Nothing of the
// file is run and nothing is kept.
func (f *Files) Read(token, pasted string) (FileShown, error) {
	if err := f.owner.SignedIn(token); err != nil {
		return FileShown{}, err
	}
	return f.read(pasted)
}

func (f *Files) read(pasted string) (FileShown, error) {
	if !f.on {
		return FileShown{}, domain.ErrFilePluginsOff
	}
	text, err := domain.ReadFileText(pasted)
	if err != nil {
		return FileShown{}, err
	}
	// What was pasted may be an assistant's whole reply, the file in one
	// block of code: the file is the block's inside, and nothing else of the
	// reply is shown, hashed or kept.
	if text, err = domain.FileOfReply(text); err != nil {
		return FileShown{}, err
	}
	manifest, err := f.reader.Manifest(text)
	if err != nil {
		return FileShown{}, err
	}
	if f.taken(manifest.Name) {
		return FileShown{}, domain.ErrFileNameTaken
	}
	shown := FileShown{Manifest: manifest, Text: text, Hash: domain.FileHash(text)}
	kept := f.records.Files()
	if at := slices.IndexFunc(kept, func(k domain.FilePlugin) bool { return k.Name == manifest.Name }); at >= 0 {
		shown.Replaces = &kept[at]
		for _, host := range manifest.Hosts {
			if !slices.Contains(kept[at].Hosts, host) {
				shown.Fresh = append(shown.Fresh, host)
			}
		}
	} else if len(kept) >= domain.FilePluginsMost {
		return FileShown{}, domain.ErrTooManyFiles
	}
	return shown, nil
}

// keeps says whether a file plugin of a name is kept, whether or not the
// server takes file plugins now.
func (f *Files) keeps(name string) bool {
	return f != nil && slices.ContainsFunc(f.records.Files(), func(k domain.FilePlugin) bool { return k.Name == name })
}

// taken says whether a name is a service plugin's: one the operator names,
// or one that is on.
func (f *Files) taken(name string) bool {
	return slices.ContainsFunc(f.named, func(n domain.NamedPlugin) bool { return n.Name == name }) ||
		slices.ContainsFunc(f.plugins.PluginsOn(), func(o domain.PluginOn) bool { return o.Name == name })
}

// Approve keeps a pasted file: the owner was shown its hosts, and gives the
// password with the approval. It widens the server (the file will be run,
// and the hosts it names will be asked from the home's address), so the
// password is given now, whatever was given before.
//
// hash is which text the owner was shown: what is kept is that text, read
// again, or nothing.
func (f *Files) Approve(token, password string, from domain.From, pasted, hash string) (domain.FilePlugin, error) {
	if err := f.owner.Confirm(token, password, from); err != nil {
		return domain.FilePlugin{}, err
	}
	shown, err := f.read(pasted)
	if err != nil {
		return domain.FilePlugin{}, err
	}
	if shown.Hash != hash {
		return domain.FilePlugin{}, domain.ErrNotTheFileShown
	}
	file := domain.FilePlugin{Manifest: shown.Manifest, Text: shown.Text, Hash: shown.Hash, Since: f.clock.Now()}
	if err := f.records.KeepFile(file); err != nil {
		return domain.FilePlugin{}, err
	}
	return file, nil
}

// TakeOut is the owner taking a file plugin out: it is asked no more, its
// rows are shown to nobody, and its text is kept no longer. It narrows the
// server, so a sign-in is enough.
func (f *Files) TakeOut(token, name string) error {
	if err := f.owner.SignedIn(token); err != nil {
		return err
	}
	if err := f.records.ForgetFile(name); err != nil {
		return err
	}
	f.mu.Lock()
	delete(f.asked, name)
	f.mu.Unlock()
	return nil
}

// Try is the owner asking a file now, and what came of it. It takes as long
// as a file may: up to its minute, after the wait for its turn. Where ctx
// ends before the file answered, it answers ErrFileAskCut.
func (f *Files) Try(ctx context.Context, token, name string) (FileAsked, error) {
	if err := f.owner.SignedIn(token); err != nil {
		return FileAsked{}, err
	}
	if !f.on {
		return FileAsked{}, domain.ErrFilePluginsOff
	}
	kept := f.records.Files()
	at := slices.IndexFunc(kept, func(k domain.FilePlugin) bool { return k.Name == name })
	if at < 0 || f.taken(name) {
		return FileAsked{}, domain.ErrNoSuchFilePlugin
	}
	return f.ask(ctx, kept[at])
}

// Tick is the server's own clock: every file whose time has come is asked,
// all at once (the boxes let a few run and the rest wait their turn). The
// first time comes FileAskFirst after the start.
func (f *Files) Tick(ctx context.Context) {
	if !f.on {
		return
	}
	now := f.clock.Now()
	var wait sync.WaitGroup
	for _, file := range f.records.Files() {
		if f.taken(file.Name) || now.Before(f.due(file)) {
			continue
		}
		wait.Go(func() { _, _ = f.ask(ctx, file) })
	}
	wait.Wait()
}

// due is when a file is asked next by the clock.
func (f *Files) due(file domain.FilePlugin) time.Time {
	f.mu.Lock()
	defer f.mu.Unlock()
	if held := f.asked[file.Name]; held != nil && held.Hash == file.Hash && !held.Next.IsZero() {
		return held.Next
	}
	return f.started.Add(domain.FileAskFirst)
}

// held is what is held of a file between asks: of this text, or nothing yet.
func (f *Files) held(file domain.FilePlugin) *fileAsked {
	f.mu.Lock()
	defer f.mu.Unlock()
	held := f.asked[file.Name]
	if held == nil || held.Hash != file.Hash {
		held = &fileAsked{asking: make(chan struct{}, 1), FileAsked: FileAsked{Hash: file.Hash}}
		f.asked[file.Name] = held
	}
	return held
}

func (f *Files) lastAsked(file domain.FilePlugin) FileAsked {
	f.mu.Lock()
	defer f.mu.Unlock()
	if held := f.asked[file.Name]; held != nil && held.Hash == file.Hash {
		return held.FileAsked
	}
	return FileAsked{Hash: file.Hash}
}

// ask runs a file in a box and asks it once. Its answer is somebody else's
// text: it is read into rows through the domain's bounds, or it is a
// failure. A failure keeps the rows of the last good answer.
//
// What the file wants fetched is fetched from the hosts the owner approved
// for it, and from nowhere else.
//
// An ask that whoever asked stopped waiting for (ctx ended: a browser that
// left, the server's own end) says nothing of the file: nothing is held of
// it, and it is no failure of the file's.
func (f *Files) ask(ctx context.Context, file domain.FilePlugin) (FileAsked, error) {
	held := f.held(file)
	select {
	case held.asking <- struct{}{}:
	case <-ctx.Done():
		return FileAsked{}, domain.ErrFileAskCut
	}
	defer func() { <-held.asking }()

	fetch := func(ctx context.Context, address string) (domain.Fetched, error) {
		return f.internet.Fetch(ctx, file.Hosts, address)
	}
	var rows []domain.Row
	var left []domain.LeftOut
	answer, err := f.box.Rows(ctx, file.Text, f.clock.Now(), fetch)
	if ctx.Err() != nil {
		return FileAsked{}, domain.ErrFileAskCut
	}
	if err == nil {
		f.reading.Lock()
		rows, left, err = f.reader.Rows(answer)
		f.reading.Unlock()
	}

	f.mu.Lock()
	defer f.mu.Unlock()
	now := f.clock.Now()
	if err != nil {
		// What was left out of an answer that was none is said with the
		// failure; the rows that are still shown are an older answer's.
		held.Why, held.WhyAt, held.Said, held.Left = err, now, "", left
		var said *domain.FileSaid
		if errors.As(err, &said) {
			held.Said = said.Text
		}
		held.Failures++
		// An error's own text never holds the file's words.
		f.report("the file plugin %s: %v", file.Name, err)
	} else {
		held.Rows, held.At, held.Left = rows, now, left
		held.Why, held.WhyAt, held.Said, held.Failures = nil, time.Time{}, "", 0
	}
	held.Next = domain.FileAskedNext(now, held.Failures)
	return held.FileAsked, nil
}

// Rows are the rows the files last answered, of those a device is answered
// from: every file's for the owner's device, and for a guest's those the
// owner lets the guest see. A row's id is told after its file's name.
// Nothing is asked of a file here: where file plugins are switched off none
// was asked, and so none has rows.
func (f *Files) Rows(guest *domain.Guest) []domain.Row {
	if f == nil {
		return nil
	}
	var rows []domain.Row
	for _, file := range f.records.Files() {
		if !sees(guest, file.Name) || f.taken(file.Name) {
			continue
		}
		for _, row := range f.lastAsked(file).Rows {
			row.ID = file.Name + "/" + row.ID
			rows = append(rows, row)
		}
	}
	return rows
}
