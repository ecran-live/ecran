package domain

import (
	"context"
	"time"
)

// What the server asks a plugin, what it tells it of who asks, and how long
// and how much it takes.

// The times a plugin is given, from the moment it is asked to the last byte
// of its answer. Each is within what an app waits for the same answer, so
// that the app is told a word rather than nothing.
const (
	// VersionsWait: a plugin may search for what there is to play, and a
	// search from cold takes most of a minute.
	VersionsWait = 50 * time.Second
	RowsWait     = 15 * time.Second
	SkipWait     = 10 * time.Second
	StartedWait  = 10 * time.Second
	// AboutWait is for a plugin's word of what it is.
	AboutWait = 5 * time.Second
	// PluginConnectWait is for a connection to a plugin: it is on the same
	// machine, or the home's network.
	PluginConnectWait = 2 * time.Second
)

// How much a plugin may answer, and to how many questions at once.
const (
	// PluginAnswerMaxBytes is the most read of an answer of versions or rows.
	PluginAnswerMaxBytes = 1 << 20
	// SmallAnswerMaxBytes is the most read of an answer of skip, of what a
	// plugin is, and of what it says to a play that began.
	SmallAnswerMaxBytes = 16 << 10
	// PluginQuestionsAtOnce is how many questions a plugin is asked at once.
	// Past it a question is not asked: a plugin that holds its answers
	// cannot gather the server's requests behind it.
	PluginQuestionsAtOnce = 16
)

// ReferenceLife is how long a version's reference stands after it was handed
// to a device: a play begun today can be asked about tonight.
const ReferenceLife = 24 * time.Hour

// Asker is what a plugin is told of the device that asks: never the device's
// credential, its name, or anything of the owner's.
type Asker struct {
	// Mark is the device's, made anew for each plugin: one plugin can tell
	// its devices apart, two cannot match theirs.
	Mark string
	// Address is where the request came from: behind a proxy, the proxy's.
	Address string
	// Player is the word for what the device runs.
	Player string
	// MayDownload is whether the plugin may start a download for this
	// question: always for the owner's devices, never for a guest's.
	MayDownload bool
}

// About is what a plugin says it is.
type About struct {
	Name    string
	Version string
	// Kinds are those it says it answers, of the ones this server asks.
	Kinds []Kind
}

// AboutNameMost and AboutVersionMost bound what a plugin says it is.
const (
	AboutNameMost    = 64
	AboutVersionMost = 32
)

// Reference names one version for the device it was handed to. The server
// seals it whole, so a device can hand back only what it was handed.
type Reference struct {
	Plugin string
	Path   string
	Asked  Asked
	Device string
	Ends   time.Time
}

// PluginCalls is how a plugin is asked. Every answer is copied member by
// member into the server's own types and held to their bounds; an answer
// that is not one of its kind is an error, and its text goes nowhere.
type PluginCalls interface {
	About(ctx context.Context, plugin NamedPlugin) (About, error)
	Versions(ctx context.Context, plugin NamedPlugin, asker Asker, asked Asked) ([]Offer, error)
	Skip(ctx context.Context, plugin NamedPlugin, asker Asker, asked Asked, path string) (Skip, error)
	Started(ctx context.Context, plugin NamedPlugin, asker Asker, asked Asked, path string) error
	Rows(ctx context.Context, plugin NamedPlugin, asker Asker) ([]Row, error)
}

// Secrets are what the server does with a secret of its own: it seals a
// version's reference, and makes a device's mark for a plugin.
type Secrets interface {
	// Ready makes the secret, where there is none yet.
	Ready() error
	Seal(Reference) ([]byte, error)
	// Open is a reference the server sealed, or ErrNotAReference.
	Open(sealed []byte) (Reference, error)
	Mark(plugin, device string) (string, error)
}

// PluginRecords is where the plugins the owner turned on are kept.
type PluginRecords interface {
	// PluginsOn are all of them, in the order they were turned on.
	PluginsOn() []PluginOn
	// TurnOn keeps one, or what it is asked, for one that is on already.
	TurnOn(PluginOn) error
	// TurnOff takes one out, and out of what every guest sees: turned on
	// again, it is no guest's. It answers ErrNoSuchPlugin when it is not on.
	TurnOff(name string) error
}

// SecretRecords is where the server's own secret is kept.
type SecretRecords interface {
	Secret() ([]byte, bool)
	// KeepSecret keeps the first one. It answers ErrSecretExists when
	// there is one already.
	KeepSecret(secret []byte, since time.Time) error
}
