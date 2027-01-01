package doubles

import (
	"context"
	"io"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Files are the file plugins that are kept, the first approved first.
func (r *Records) Files() []domain.FilePlugin {
	r.mu.Lock()
	defer r.mu.Unlock()
	return slices.Clone(r.files)
}

// KeepFile keeps one, in the place of one of the same name.
func (r *Records) KeepFile(file domain.FilePlugin) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.files, func(f domain.FilePlugin) bool { return f.Name == file.Name })
	if at >= 0 {
		r.files[at] = file
		return nil
	}
	if len(r.files) >= domain.FilePluginsMost {
		return domain.ErrTooManyFiles
	}
	r.files = append(r.files, file)
	return nil
}

// ForgetFile takes one out, and out of what every guest sees.
func (r *Records) ForgetFile(name string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.files, func(f domain.FilePlugin) bool { return f.Name == name })
	if at < 0 {
		return domain.ErrNoSuchFilePlugin
	}
	r.files = slices.Delete(r.files, at, at+1)
	if slices.ContainsFunc(r.plugins, func(p domain.PluginOn) bool { return p.Name == name }) {
		return nil
	}
	for i := range r.guests {
		r.guests[i].Plugins = slices.DeleteFunc(slices.Clone(r.guests[i].Plugins), func(p string) bool { return p == name })
	}
	return nil
}

// Box is a box that runs no file: it answers what a test tells it to, and
// notes what it was handed.
type Box struct {
	mu sync.Mutex
	// Answer is called for each ask, with the file's text and the fetch it
	// was handed. Where it is nil the box answers a list of no rows.
	Answer func(ctx context.Context, file string, now time.Time, fetch domain.Fetch) ([]byte, error)
	asked  []string
}

// Rows answers as the test said.
func (b *Box) Rows(ctx context.Context, file string, now time.Time, fetch domain.Fetch) ([]byte, error) {
	b.mu.Lock()
	b.asked = append(b.asked, file)
	answer := b.Answer
	b.mu.Unlock()
	if answer == nil {
		return []byte(`{"rows":[]}`), nil
	}
	return answer(ctx, file, now, fetch)
}

// Asked are the texts the box was handed, in order.
func (b *Box) Asked() []string {
	b.mu.Lock()
	defer b.mu.Unlock()
	return slices.Clone(b.asked)
}

// Internet is an internet that is not there: it notes what it was asked to
// fetch, and for which hosts, and answers what a test tells it to.
type Internet struct {
	mu sync.Mutex
	// Answer is called for each fetch. Where it is nil the fetch is refused.
	Answer func(approved []string, address string) (domain.Fetched, error)
	// File is called for each fetch of a release's file, with the size
	// that was asked for: it answers a status and the bytes the host gives.
	File    func(address string, size int64) (int, []byte, error)
	fetched []Fetch
}

// Fetch is one fetch the internet was asked for.
type Fetch struct {
	Approved []string
	Address  string
	// Key is the key a fetch was made with, or nothing.
	Key string
}

// Fetch answers as the test said.
func (i *Internet) Fetch(ctx context.Context, approved []string, address string) (domain.Fetched, error) {
	return i.FetchWithKey(ctx, approved, address, "")
}

// FetchWithKey answers as the test said, and notes the key.
func (i *Internet) FetchWithKey(_ context.Context, approved []string, address, key string) (domain.Fetched, error) {
	i.mu.Lock()
	i.fetched = append(i.fetched, Fetch{slices.Clone(approved), address, key})
	answer := i.Answer
	i.mu.Unlock()
	if answer == nil {
		return domain.Fetched{}, domain.ErrFetchSilent
	}
	return answer(approved, address)
}

// FetchInto answers a file as the test said with File, and notes the fetch.
// Where File is nil, no host has the file.
func (i *Internet) FetchInto(_ context.Context, approved []string, address string, size int64, into io.Writer) (int, error) {
	i.mu.Lock()
	i.fetched = append(i.fetched, Fetch{slices.Clone(approved), address, ""})
	file := i.File
	i.mu.Unlock()
	if file == nil {
		return 404, nil
	}
	status, body, err := file(address, size)
	if err != nil || status != 200 {
		return status, err
	}
	if _, err := into.Write(body); err != nil {
		return 0, err
	}
	return 200, nil
}

// Fetched are the fetches the internet was asked for, in order.
func (i *Internet) Fetched() []Fetch {
	i.mu.Lock()
	defer i.mu.Unlock()
	return slices.Clone(i.fetched)
}
