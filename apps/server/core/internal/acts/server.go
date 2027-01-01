package acts

import (
	"sync"

	"ecran.live/server/internal/domain"
)

// Server is the owner's acts on the server itself: what it is called, and
// how it stands with being found on the home's network.
//
// The name is the variable's where whoever started the server set it, and
// the page then gives none; otherwise the one the owner gave at the page,
// which is kept; otherwise the server's own. A name the owner gives is what
// every app on the network is shown and what a guest's link says, so it
// takes the password, given with the name itself.
type Server struct {
	owner *Owner
	names domain.NameRecords
	clock domain.Clock
	// given is the variable's name, which rules where there is one.
	given string
	// records is the folder the server keeps its records in, for its owner
	// to be told.
	records string

	mu         sync.Mutex
	announcing domain.Announcing
	updates    *Updates
}

// NewServer puts the acts together. given is the name of the variable, or
// nothing; records the folder the records are kept in.
func NewServer(owner *Owner, names domain.NameRecords, clock domain.Clock, given, records string) *Server {
	return &Server{owner: owner, names: names, clock: clock, given: given, records: records}
}

// AnnouncedBy hands the acts what tells the home's network of the server,
// once the server listens.
func (s *Server) AnnouncedBy(announcing domain.Announcing) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.announcing = announcing
}

func (s *Server) announced() domain.Announcing {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.announcing
}

// ToldBy hands the acts what asks whether a newer version of the server is
// out, for the owner's page to say.
func (s *Server) ToldBy(updates *Updates) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.updates = updates
}

func (s *Server) told() *Updates {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.updates
}

// Name is what the server is called now.
func (s *Server) Name() string {
	if s.given != "" {
		return s.given
	}
	if kept, has := s.names.ServerName(); has {
		return kept
	}
	return domain.ServerName
}

// ServerState is the server as its own page shows it to the owner.
type ServerState struct {
	Name string
	// Ruled: the name was given in a variable when the server was started,
	// and the page gives none. Waiting is the name given at the page that is
	// kept meanwhile and not used, where there is one.
	Ruled   bool
	Waiting string
	// Finding is how the server stands with being found, now.
	Finding domain.Finding
	// Records is the folder the server keeps its records in.
	Records string
	// Updates is how the server stands with hearing of a newer version of
	// itself, now. A server that nothing asks for is one that asks nobody.
	Updates domain.Updates
}

// State is the server, for the owner.
func (s *Server) State(token string) (ServerState, error) {
	if err := s.owner.SignedIn(token); err != nil {
		return ServerState{}, err
	}
	state := ServerState{Name: s.Name(), Ruled: s.given != "", Records: s.records, Finding: domain.Finding{Alone: true},
		Updates: domain.Updates{NoRelease: true}}
	if kept, has := s.names.ServerName(); has && state.Ruled {
		state.Waiting = kept
	}
	if announcing := s.announced(); announcing != nil {
		state.Finding = announcing.Finding()
	}
	if updates := s.told(); updates != nil {
		state.Updates = updates.State()
	}
	return state, nil
}

// ChooseUpdates keeps what the owner chose of the updates: what to be told
// of, which releases the server follows, whether a newer version's file is
// fetched by itself, and whether that version is installed by itself once
// nothing has played for a while. It changes what the server tells, what it
// asks the update feed for, and when it passes on the word to install a
// file the project's signed list names; it gives the server no reach it had
// not, and takes the sign-in.
func (s *Server) ChooseUpdates(token, check, channel, fetch, install string) error {
	if err := s.owner.SignedIn(token); err != nil {
		return err
	}
	updates := s.told()
	if updates == nil {
		return domain.ErrUpdatesNoRelease
	}
	return updates.Choose(check, channel, fetch, install)
}

// AskForUpdates has the update feed asked now, for the owner: where the
// server asks it at all, and not more often than two asks may be.
func (s *Server) AskForUpdates(token string) error {
	if err := s.owner.SignedIn(token); err != nil {
		return err
	}
	if updates := s.told(); updates != nil {
		updates.AskNow()
	}
	return nil
}

// FetchUpdate has the file of the newer version fetched now, for the owner:
// where something installs it here.
func (s *Server) FetchUpdate(token string) error {
	if err := s.owner.SignedIn(token); err != nil {
		return err
	}
	updates := s.told()
	if updates == nil {
		return domain.ErrNoInstaller
	}
	return updates.FetchNow()
}

// InstallUpdate passes the owner's word on, that the newer version that was
// fetched be installed now. It takes the sign-in and no password: what is
// installed is a file the project signed for, of a newer version than runs,
// and the act gives the server no reach it had not. It ends what plays.
func (s *Server) InstallUpdate(token string) error {
	if err := s.owner.SignedIn(token); err != nil {
		return err
	}
	updates := s.told()
	if updates == nil {
		return domain.ErrNoInstaller
	}
	return updates.Install()
}

// Rename gives the server another name, on the password given with it: it
// is kept, and told to the home's network at once.
func (s *Server) Rename(token, password string, from domain.From, given string) error {
	if err := s.owner.Confirm(token, password, from); err != nil {
		return err
	}
	if s.given != "" {
		return domain.ErrNameRuled
	}
	name, err := domain.ReadServerName(given)
	if err != nil {
		return err
	}
	if err := s.names.KeepServerName(name, s.clock.Now()); err != nil {
		return err
	}
	if announcing := s.announced(); announcing != nil {
		announcing.Call(name)
	}
	return nil
}
