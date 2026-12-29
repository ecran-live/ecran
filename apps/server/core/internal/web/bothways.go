package web

import (
	"crypto/tls"
	"errors"
	"net"
	"sync"
	"time"
)

// encryptedBegins is the first byte of every TLS connection: the kind of
// its first record, a handshake. No HTTP request begins with it.
const encryptedBegins = 0x16

// BothWays is a listener that takes plain HTTP and TLS on one port, told
// apart by a connection's first byte. A device has one address to keep, and
// the server one port to be let through a firewall.
//
// certificate is asked at every TLS connection: the server's key is made
// when its first device is paired, and is shown from then on.
//
// A connection that says nothing is waited for beside the others, as long
// as a request's head is, and then ended: it holds up nobody.
func BothWays(listener net.Listener, certificate func() (*tls.Certificate, error), limits Limits) net.Listener {
	b := &bothWays{
		Listener: listener,
		within:   limits.ReadHeader,
		config: &tls.Config{
			MinVersion: tls.VersionTLS13,
			// A play is cut, and its deadlines are moved, a connection at a
			// time: HTTP/2 would put several on one.
			NextProtos: []string{"http/1.1"},
			// Every connection shows the key. A resumed one would not, and a
			// device would take it for the server's at its word.
			SessionTicketsDisabled: true,
			GetCertificate:         func(*tls.ClientHelloInfo) (*tls.Certificate, error) { return certificate() },
		},
		taken:  make(chan taken),
		gone:   make(chan struct{}),
		silent: map[net.Conn]struct{}{},
	}
	go b.take()
	return b
}

type taken struct {
	conn net.Conn
	err  error
}

type bothWays struct {
	net.Listener
	config *tls.Config
	within time.Duration
	taken  chan taken

	once sync.Once
	gone chan struct{}
	// silent are the connections that have not said a byte yet.
	mu     sync.Mutex
	silent map[net.Conn]struct{}
}

func (b *bothWays) Accept() (net.Conn, error) {
	select {
	case t := <-b.taken:
		return t.conn, t.err
	case <-b.gone:
		return nil, net.ErrClosed
	}
}

// Close ends the listener, and the connections nobody has been given yet.
func (b *bothWays) Close() error {
	err := net.ErrClosed
	b.once.Do(func() {
		err = b.Listener.Close()
		close(b.gone)
		b.mu.Lock()
		defer b.mu.Unlock()
		for conn := range b.silent {
			conn.Close()
		}
	})
	return err
}

func (b *bothWays) take() {
	for {
		conn, err := b.Listener.Accept()
		if err != nil {
			b.hand(taken{err: err})
			// One that passes (no file left to open) is the HTTP server's to
			// wait out; it asks again.
			var passing interface{ Temporary() bool }
			if errors.As(err, &passing) && passing.Temporary() {
				continue
			}
			return
		}
		go b.tell(conn)
	}
}

// tell reads a connection's first byte and hands it on as what it is.
func (b *bothWays) tell(conn net.Conn) {
	if !b.wait(conn) {
		conn.Close()
		return
	}
	conn.SetReadDeadline(time.Now().Add(b.within))
	var first [1]byte
	_, err := conn.Read(first[:])
	b.mu.Lock()
	delete(b.silent, conn)
	b.mu.Unlock()
	if err != nil {
		conn.Close()
		return
	}
	conn.SetReadDeadline(time.Time{})
	var whole net.Conn = &begun{Conn: conn, first: first[:]}
	if first[0] == encryptedBegins {
		whole = tls.Server(whole, b.config)
	}
	b.hand(taken{conn: whole})
}

// wait notes a connection as one that has said nothing; false once the
// listener is gone.
func (b *bothWays) wait(conn net.Conn) bool {
	b.mu.Lock()
	defer b.mu.Unlock()
	select {
	case <-b.gone:
		return false
	default:
		b.silent[conn] = struct{}{}
		return true
	}
}

func (b *bothWays) hand(t taken) {
	select {
	case b.taken <- t:
	case <-b.gone:
		if t.conn != nil {
			t.conn.Close()
		}
	}
}

// begun is a connection whose first byte was read already, and is read
// again before the rest.
type begun struct {
	net.Conn
	first []byte
}

func (c *begun) Read(p []byte) (int, error) {
	if len(c.first) > 0 && len(p) > 0 {
		n := copy(p, c.first)
		c.first = c.first[n:]
		return n, nil
	}
	return c.Conn.Read(p)
}

// CloseWrite lets the HTTP server end its side and go on hearing the other,
// so that a refusal is read before the connection is gone.
func (c *begun) CloseWrite() error {
	if half, can := c.Conn.(interface{ CloseWrite() error }); can {
		return half.CloseWrite()
	}
	return nil
}
