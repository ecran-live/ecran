// Package child is the server as the app's child: started by the app, its
// lines read from a pipe as they come, ended when the app says so or ends.
//
// The server is the app's child, and not a service of the system's own: it
// then runs as the person who opened the app, and sees the folders and the
// drives that person sees; a first start's word is read from a pipe and is
// in no file; and the records' folder is named by the app.
package child

import (
	"io"
	"os/exec"
	"sync"
	"time"

	"ecran.live/server-windows/internal/piece"
)

// Patience is how long the server is given to end before it is ended.
const Patience = 10 * time.Second

// Server is the server's program and what it is told.
type Server struct {
	program     string
	environment []string
	patience    time.Duration

	// Heard is given each line the server wrote, in its order.
	Heard func(piece.Line)
	// Over is told that the server's program is over and everything it
	// wrote was heard: stopped by the app, or by itself.
	Over func(stopped bool)

	mu       sync.Mutex
	running  *exec.Cmd
	stopping bool
	done     chan struct{}
}

// New is the server at the path given, told what is given and nothing else.
func New(program string, environment []string, patience time.Duration) *Server {
	return &Server{program: program, environment: environment, patience: patience,
		Heard: func(piece.Line) {}, Over: func(bool) {}}
}

// Runs says whether the server's program is there.
func (s *Server) Runs() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.running != nil
}

// Start starts the server, where it does not run.
func (s *Server) Start() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.running != nil {
		return nil
	}
	cmd := exec.Command(s.program)
	// An environment that is given is the whole of it: a nil one would be
	// the app's own.
	cmd.Env = append([]string{}, s.environment...)
	apart(cmd)
	pipe, err := cmd.StdoutPipe()
	if err != nil {
		return err
	}
	cmd.Stderr = cmd.Stdout
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan struct{})
	s.running, s.stopping, s.done = cmd, false, done
	go s.read(cmd, pipe, done)
	return nil
}

// read hears the server to its end. Over is said once, after the last line:
// why a server did not start is its last line.
func (s *Server) read(cmd *exec.Cmd, pipe io.Reader, done chan struct{}) {
	var reading piece.Reading
	bytes := make([]byte, 4096)
	for {
		n, err := pipe.Read(bytes)
		for _, line := range reading.Take(bytes[:n]) {
			s.Heard(line)
		}
		if err != nil {
			break
		}
	}
	cmd.Wait()
	s.mu.Lock()
	stopped := s.stopping
	s.running = nil
	s.mu.Unlock()
	close(done)
	s.Over(stopped)
}

// Stop ends the server and waits until it is over: asked first, and ended
// where it is still there when the patience is over.
func (s *Server) Stop() {
	s.mu.Lock()
	cmd, done := s.running, s.done
	if cmd == nil {
		s.mu.Unlock()
		return
	}
	s.stopping = true
	s.mu.Unlock()
	if err := ask(cmd); err != nil {
		cmd.Process.Kill()
	}
	select {
	case <-done:
	case <-time.After(s.patience):
		cmd.Process.Kill()
		<-done
	}
}
