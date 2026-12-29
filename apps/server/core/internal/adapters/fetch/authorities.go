package fetch

import (
	"crypto/x509"
	"sync"

	"golang.org/x/crypto/x509roots/fallback/bundle"
)

// A host's certificate is held to the authorities the system trusts. A
// system may have none: a container's image that holds the server and
// nothing else, a machine set up with the least. Every host's certificate
// would then be refused, in words that blame the host.
//
// So the server is built with a list of its own, the Go team's copy of the
// authorities Mozilla trusts, and Go is told of it once, before the first
// fetcher is made: Go uses it where the system gives none, and nowhere else.
// It is as old as the build. A system's own list is kept up by the system,
// which is why that one is used wherever it is there.
//
// It is read here and not as the program starts: a box's child is this very
// program, asks nobody, and is started for every ask.
var authorities sync.Once

func ownAuthorities() {
	authorities.Do(func() {
		pool, _ := builtIn()
		x509.SetFallbackRoots(pool)
	})
}

// builtIn is the list the server is built with, and how many it holds.
func builtIn() (*x509.CertPool, int) {
	pool, held := x509.NewCertPool(), 0
	for root := range bundle.Roots() {
		if trusted(pool, root) {
			held++
		}
	}
	return pool, held
}

// trusted puts one authority of the list among those a host is held to. An
// authority whose trust ends for certificates made after a day carries that
// day with it: what it vouched for later is refused as if nobody had.
func trusted(pool *x509.CertPool, root bundle.Root) bool {
	certificate, err := x509.ParseCertificate(root.Certificate)
	if err != nil {
		return false
	}
	if root.Constraint != nil {
		pool.AddCertWithConstraint(certificate, root.Constraint)
	} else {
		pool.AddCert(certificate)
	}
	return true
}
