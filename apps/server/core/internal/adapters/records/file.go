// Package records keeps the server's records in one file, written whole.
//
// The records are few and small (the owner, the server's key, the devices,
// the guests, the plugins turned on, the server's secret, the ids the owner typed for
// files of the collection, the file plugins, the folders and the name the
// owner gave at the page, the profiles of the home's people and of a guest's), so the whole of them is held
// in memory and the file is
// written anew at every change: to a file beside it, forced to the disk,
// then put in the old one's place, so that the file is at any moment either
// the records before the change or the records after it.
package records

import (
	"bytes"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json/jsontext"
	json "encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

const (
	fileName   = "records.json"
	lockName   = "lock"
	tempPrefix = "records.json.new-"
	// version is the file's shape. A file of another one is refused. It
	// moves when a member changes what it means or goes; a member that is
	// added does not move it, since a server refuses a file with a member
	// it does not know.
	version = 1
	// maxBytes is the most that is read of the file, and so the most that
	// is written of it.
	maxBytes = 4 << 20
)

var (
	// ErrNoFolder: the folder the records are kept in is not there. The
	// server does not make it: a disk that is not mounted would then look
	// like a server nobody owns yet.
	ErrNoFolder = errors.New("the records' folder is not there")
	// ErrUnreadable: there is a records file and it cannot be taken as one.
	// It is left as it is, and the server does not start on it.
	ErrUnreadable = errors.New("the records file cannot be read as one")
	// ErrInUse: another server has the folder.
	ErrInUse = errors.New("another server is using the records' folder")
)

// document is the file, whole.
type document struct {
	Version int          `json:"version"`
	Owner   *ownerRecord `json:"owner,omitzero"`
	// Key is the server's own key, which the devices paired with it hold
	// its public half of.
	Key     *keyRecord     `json:"key,omitzero"`
	Devices []deviceRecord `json:"devices,omitzero"`
	// Guests are who the owner let in, and what each of them sees.
	Guests []guestRecord `json:"guests,omitzero"`
	// Plugins are those the owner turned on, and what each is asked.
	Plugins []pluginRecord `json:"plugins,omitzero"`
	// Secret is the server's own, which references are sealed and marks
	// made under.
	Secret *secretRecord `json:"secret,omitzero"`
	// Matches are the ids the owner typed for files of the collection.
	Matches []matchRecord `json:"matches,omitzero"`
	// Files are the file plugins the owner approved, each with its text.
	Files []fileRecord `json:"files,omitzero"`
	// Folders are the collection's folders the owner named at the page.
	Folders []folderRecord `json:"folders,omitzero"`
	// Name is what the owner called the server at the page.
	Name *nameRecord `json:"name,omitzero"`
	// Profiles are the people who watch: the home's, and those under a
	// guest.
	Profiles []profileRecord `json:"profiles,omitzero"`
	// Catalogue is the key the owner typed for the catalogue's source.
	Catalogue *catalogueRecord `json:"catalogue,omitzero"`
	// Updates is what the owner chose of the updates, and the newest list
	// of each kind the server held.
	Updates *updatesRecord `json:"updates,omitzero"`
}

// updatesRecord is what is kept of the updates: the owner's choice, where
// they made one, and the newest stable release's list and the newest beta's
// that were held, where one was.
type updatesRecord struct {
	Check   string `json:"check,omitzero"`
	Channel string `json:"channel,omitzero"`
	// Fetch is when the file of a newer version is fetched, where the owner
	// of a server that something installs said so.
	Fetch string `json:"fetch,omitzero"`
	// Install is "itself" where the owner switched on that a fetched version
	// is installed by the server's own word too, and is not written else.
	Install string      `json:"install,omitzero"`
	Since   time.Time   `json:"since,omitzero"`
	Stable  *heldRecord `json:"stable,omitzero"`
	Beta    *heldRecord `json:"beta,omitzero"`
	// Tried is the version the server last said by itself be installed.
	Tried *triedRecord `json:"tried,omitzero"`
}

// triedRecord is the one try by itself: the version, and the moment.
type triedRecord struct {
	Version string    `json:"version"`
	At      time.Time `json:"at"`
}

// tried is the try that is kept; the zero one where there is none.
func (r updatesRecord) tried() (domain.InstallTry, error) {
	if r.Tried == nil {
		return domain.InstallTry{}, nil
	}
	try, ok := domain.ReadInstallTry(r.Tried.Version, r.Tried.At)
	if !ok {
		return domain.InstallTry{}, errors.New("a version installed by itself that is no release's, or at no moment")
	}
	return try, nil
}

// heldRecord is a list that was held: its version, its day and the lowest
// safe version it said; and of its files the one line of the file that is
// installed where the server runs, where there is such a one.
type heldRecord struct {
	Version string          `json:"version"`
	Day     time.Time       `json:"day"`
	Safe    string          `json:"safe"`
	File    *heldFileRecord `json:"file,omitzero"`
}

// heldFileRecord is a file's line of a list: its name, its size and its hash.
type heldFileRecord struct {
	Name   string `json:"name"`
	Size   int64  `json:"size"`
	SHA256 string `json:"sha256"`
}

func heldOf(held domain.HeldRelease) *heldRecord {
	if held.IsNone() {
		return nil
	}
	kept := &heldRecord{Version: held.Version.String(), Day: held.Day.UTC(), Safe: held.Safe.String()}
	if !held.File.IsNone() {
		kept.File = &heldFileRecord{Name: held.File.Name, Size: held.File.Size, SHA256: held.File.SHA256}
	}
	return kept
}

// choice is what the owner chose, and whether they chose: both words or
// neither.
func (r updatesRecord) choice() (domain.UpdateChoice, bool, error) {
	if r.Check == "" && r.Channel == "" && r.Fetch == "" && r.Install == "" {
		return domain.UpdateChoice{}, false, nil
	}
	check, isCheck := domain.ReadUpdateCheck(r.Check)
	channel, isChannel := domain.ReadUpdateChannel(r.Channel)
	_, isFetch := domain.ReadUpdateFetch(r.Fetch)
	install, isInstall := domain.ReadUpdateInstall(r.Install)
	if !isCheck || !isChannel || !isFetch || !isInstall {
		return domain.UpdateChoice{}, false, errors.New("a choice of the updates that is none the page offers")
	}
	return domain.UpdateChoice{Check: check, Channel: channel, Fetch: domain.UpdateFetch(r.Fetch), Install: install}, true, nil
}

// held is the two lists that were held, each of the kind it is kept as.
func (r updatesRecord) held() (stable, beta domain.HeldRelease, err error) {
	for _, one := range []struct {
		kind domain.UpdateChannel
		kept *heldRecord
		into *domain.HeldRelease
	}{{domain.ChannelStable, r.Stable, &stable}, {domain.ChannelBeta, r.Beta, &beta}} {
		if one.kept == nil {
			continue
		}
		held, ok := domain.ReadHeldRelease(one.kind, one.kept.Version, one.kept.Safe, one.kept.Day)
		if !ok {
			return domain.HeldRelease{}, domain.HeldRelease{}, errors.New("a held list of a release that is none of its kind")
		}
		if line := one.kept.File; line != nil {
			file, ok := domain.ReadHeldFile(line.Name, line.Size, line.SHA256)
			if !ok {
				return domain.HeldRelease{}, domain.HeldRelease{}, errors.New("a held list with a file's line that no list has")
			}
			held = held.With(file)
		}
		*one.into = held
	}
	return stable, beta, nil
}

// folderRecord is a folder of the collection as the owner named it: its
// whole path on the server's machine.
type folderRecord struct {
	Folder string    `json:"folder"`
	Since  time.Time `json:"since"`
}

func (r folderRecord) folder() (domain.NamedFolder, error) {
	if read, err := domain.ReadFolder(r.Folder); err != nil || read != r.Folder {
		return domain.NamedFolder{}, errors.New("a folder of the collection that is no whole path of a folder on this system")
	}
	return domain.NamedFolder{Folder: r.Folder, Since: r.Since}, nil
}

// nameRecord is the name the owner gave the server.
type nameRecord struct {
	Name  string    `json:"name"`
	Since time.Time `json:"since"`
}

func (r nameRecord) name() (string, error) {
	if read, err := domain.ReadServerName(r.Name); err != nil || read != r.Name {
		return "", errors.New("a name of the server's that is not one it may have")
	}
	return r.Name, nil
}

// fileRecord is a file plugin as it is kept: what its head said when the
// owner approved it, and its text, with the hash that says which text it is.
type fileRecord struct {
	Name    string    `json:"name"`
	Version string    `json:"version"`
	Hosts   []string  `json:"hosts"`
	Text    string    `json:"text"`
	Hash    string    `json:"hash"`
	Since   time.Time `json:"since"`
}

func (r fileRecord) file() (domain.FilePlugin, error) {
	name, version := r.Name, r.Version
	kinds, hosts := []string{string(domain.KindRows)}, append([]string{}, r.Hosts...)
	manifest, err := domain.ReadManifest(&name, &version, &kinds, &hosts)
	if err != nil {
		return domain.FilePlugin{}, errors.New("a file plugin whose name, version or hosts are not what they may be")
	}
	if _, err := domain.ReadFileText(r.Text); err != nil || domain.FileHash(r.Text) != r.Hash {
		return domain.FilePlugin{}, errors.New("a file plugin whose text is not the one its hash says")
	}
	return domain.FilePlugin{Manifest: manifest, Text: r.Text, Hash: r.Hash, Since: r.Since}, nil
}

func fileRecordOf(file domain.FilePlugin) fileRecord {
	return fileRecord{Name: file.Name, Version: file.Version, Hosts: append([]string{}, file.Hosts...), Text: file.Text, Hash: file.Hash, Since: file.Since.UTC()}
}

type matchRecord struct {
	Folder string    `json:"folder"`
	Path   string    `json:"path"`
	Kind   string    `json:"kind"`
	IMDb   string    `json:"imdb"`
	Since  time.Time `json:"since"`
}

func (m matchRecord) match() (domain.Match, error) {
	title, err := domain.ReadTitle(m.Kind, m.IMDb)
	if err != nil || m.Folder == "" || m.Path == "" {
		return domain.Match{}, errors.New("an id typed without its folder, its path or a title")
	}
	return domain.Match{Folder: m.Folder, Path: m.Path, Title: title, Since: m.Since}, nil
}

func matchRecordOf(m domain.Match) matchRecord {
	return matchRecord{Folder: m.Folder, Path: m.Path, Kind: string(m.Kind), IMDb: m.IMDb, Since: m.Since.UTC()}
}

type pluginRecord struct {
	Name  string    `json:"name"`
	Kinds []string  `json:"kinds"`
	Since time.Time `json:"since"`
}

func (p pluginRecord) plugin() (domain.PluginOn, error) {
	on := domain.PluginOn{Name: p.Name, Since: p.Since}
	if _, err := domain.ReadPluginName(p.Name); err != nil || len(p.Kinds) == 0 {
		return on, errors.New("a plugin without its name or its kinds")
	}
	for _, named := range p.Kinds {
		kind, ok := domain.ReadKind(named)
		if !ok || on.Asks(kind) {
			return on, errors.New("a plugin with a kind that is not one, or one twice")
		}
		on.Kinds = append(on.Kinds, kind)
	}
	return on, nil
}

func pluginRecordOf(on domain.PluginOn) pluginRecord {
	record := pluginRecord{Name: on.Name, Since: on.Since.UTC()}
	for _, kind := range on.Kinds {
		record.Kinds = append(record.Kinds, string(kind))
	}
	return record
}

type secretRecord struct {
	// Value is the secret, in base64.
	Value string    `json:"value"`
	Since time.Time `json:"since"`
}

// secretBytes is how long the server's secret is.
const secretBytes = 32

type keyRecord struct {
	// Private is the key as the server's key maker wrote it, in base64.
	Private string    `json:"private"`
	Since   time.Time `json:"since"`
}

type deviceRecord struct {
	ID string `json:"id"`
	// Secret is the SHA-256 of the device's secret, in hex.
	Secret   string    `json:"secret"`
	Name     string    `json:"name"`
	Platform string    `json:"platform,omitzero"`
	Since    time.Time `json:"since"`
	// Used is the day the device was last used, and no more than the day.
	Used string `json:"used,omitzero"`
	// Guest is the id of the guest whose it is; without one it is the
	// owner's.
	Guest string `json:"guest,omitzero"`
}

func (d deviceRecord) device() (domain.Device, error) {
	secret, err := hex.DecodeString(d.Secret)
	if err != nil || len(secret) != sha256.Size || d.ID == "" || d.Name == "" {
		return domain.Device{}, errors.New("a device without its id, its name or its secret's hash")
	}
	return domain.Device{ID: d.ID, Secret: [sha256.Size]byte(secret), Name: d.Name, Platform: d.Platform, Since: d.Since, Used: d.Used, Guest: d.Guest}, nil
}

func recordOf(d domain.Device) deviceRecord {
	return deviceRecord{ID: d.ID, Secret: hex.EncodeToString(d.Secret[:]), Name: d.Name, Platform: d.Platform, Since: d.Since.UTC(), Used: d.Used, Guest: d.Guest}
}

type ownerRecord struct {
	Password string    `json:"password"`
	Since    time.Time `json:"since"`
}

// File is the records, read once and held; every change writes the file.
type File struct {
	dir  string
	lock io.Closer

	mu  sync.Mutex
	doc document
}

// Open takes the folder for this server alone and reads the records in it.
// A folder without a records file is a server that has none yet.
func Open(dir string) (*File, error) {
	info, err := os.Stat(dir)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, fmt.Errorf("%w: %s", ErrNoFolder, dir)
	}
	if err != nil {
		return nil, fmt.Errorf("%w: %s: %v", ErrNoFolder, dir, err)
	}
	if !info.IsDir() {
		return nil, fmt.Errorf("%w: %s is not a folder", ErrNoFolder, dir)
	}
	lock, err := lockFolder(filepath.Join(dir, lockName))
	if err != nil {
		return nil, err
	}
	f := &File{dir: dir, lock: lock, doc: document{Version: version}}
	if err := f.read(); err != nil {
		lock.Close()
		return nil, err
	}
	f.removeLeftovers()
	return f, nil
}

// Close lets the folder go.
func (f *File) Close() error {
	return f.lock.Close()
}

// Owner is the owner's record, and whether there is one.
func (f *File) Owner() (domain.Owner, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Owner == nil {
		return domain.Owner{}, false
	}
	return domain.Owner{Password: f.doc.Owner.Password, Since: f.doc.Owner.Since}, true
}

// MakeOwner keeps the first owner.
func (f *File) MakeOwner(owner domain.Owner) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Owner != nil {
		return domain.ErrOwnerExists
	}
	return f.change(func(doc *document) {
		doc.Owner = &ownerRecord{Password: owner.Password, Since: owner.Since.UTC()}
	})
}

// ChangeOwner replaces the owner's record.
func (f *File) ChangeOwner(owner domain.Owner) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Owner == nil {
		return domain.ErrNoOwner
	}
	return f.change(func(doc *document) {
		doc.Owner = &ownerRecord{Password: owner.Password, Since: owner.Since.UTC()}
	})
}

// Devices are the paired devices, the first paired first.
func (f *File) Devices() []domain.Device {
	f.mu.Lock()
	defer f.mu.Unlock()
	devices := make([]domain.Device, 0, len(f.doc.Devices))
	for _, record := range f.doc.Devices {
		device, _ := record.device()
		devices = append(devices, device)
	}
	return devices
}

// Device is the one with an id, and whether there is one.
func (f *File) Device(id string) (domain.Device, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := f.at(id)
	if at < 0 {
		return domain.Device{}, false
	}
	device, _ := f.doc.Devices[at].device()
	return device, true
}

func (f *File) at(id string) int {
	return slices.IndexFunc(f.doc.Devices, func(d deviceRecord) bool { return d.ID == id })
}

// AddDevice keeps one more device.
func (f *File) AddDevice(device domain.Device) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if device.Guest != "" && f.guestAt(device.Guest) < 0 {
		return domain.ErrNoSuchGuest
	}
	return f.addDevice(device, func(*document) {})
}

// addDevice keeps one more device, with what else changes in the same step.
func (f *File) addDevice(device domain.Device, also func(*document)) error {
	if f.at(device.ID) >= 0 {
		return domain.ErrDeviceExists
	}
	if len(f.doc.Devices) >= domain.MaxDevices {
		return domain.ErrTooManyDevices
	}
	return f.change(func(doc *document) {
		doc.Devices = append(slices.Clone(doc.Devices), recordOf(device))
		also(doc)
	})
}

// RemoveDevice takes one out.
func (f *File) RemoveDevice(id string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := f.at(id)
	if at < 0 {
		return domain.ErrNoSuchDevice
	}
	return f.change(func(doc *document) {
		doc.Devices = slices.Delete(slices.Clone(doc.Devices), at, at+1)
	})
}

// DeviceUsed notes the day a device was last used.
func (f *File) DeviceUsed(id, day string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := f.at(id)
	if at < 0 {
		return domain.ErrNoSuchDevice
	}
	if f.doc.Devices[at].Used == day {
		return nil
	}
	return f.change(func(doc *document) {
		doc.Devices = slices.Clone(doc.Devices)
		doc.Devices[at].Used = day
	})
}

// ServerKey is the server's private key, and whether there is one.
func (f *File) ServerKey() ([]byte, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Key == nil {
		return nil, false
	}
	private, _ := base64.StdEncoding.DecodeString(f.doc.Key.Private)
	return private, true
}

// KeepServerKey keeps the server's first key.
func (f *File) KeepServerKey(private []byte, since time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Key != nil {
		return domain.ErrServerKeyExists
	}
	return f.change(func(doc *document) {
		doc.Key = &keyRecord{Private: base64.StdEncoding.EncodeToString(private), Since: since.UTC()}
	})
}

// PluginsOn are the plugins the owner turned on, in the order they were.
func (f *File) PluginsOn() []domain.PluginOn {
	f.mu.Lock()
	defer f.mu.Unlock()
	plugins := make([]domain.PluginOn, 0, len(f.doc.Plugins))
	for _, record := range f.doc.Plugins {
		on, _ := record.plugin()
		plugins = append(plugins, on)
	}
	return plugins
}

// TurnOn keeps a plugin that was turned on, or what one that is on already
// is asked.
func (f *File) TurnOn(on domain.PluginOn) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Plugins, func(p pluginRecord) bool { return p.Name == on.Name })
	if at < 0 && len(f.doc.Plugins) >= domain.MaxPlugins {
		return domain.ErrTooManyPlugins
	}
	return f.change(func(doc *document) {
		doc.Plugins = slices.Clone(doc.Plugins)
		if at < 0 {
			doc.Plugins = append(doc.Plugins, pluginRecordOf(on))
		} else {
			doc.Plugins[at] = pluginRecordOf(on)
		}
	})
}

// TurnOff takes a plugin out, and out of what every guest sees.
func (f *File) TurnOff(name string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Plugins, func(p pluginRecord) bool { return p.Name == name })
	if at < 0 {
		return domain.ErrNoSuchPlugin
	}
	return f.change(func(doc *document) {
		doc.Plugins = slices.Delete(slices.Clone(doc.Plugins), at, at+1)
		doc.Guests = slices.Clone(doc.Guests)
		for i := range doc.Guests {
			doc.Guests[i].Plugins = slices.DeleteFunc(slices.Clone(doc.Guests[i].Plugins), func(p string) bool { return p == name })
		}
	})
}

// Secret is the server's own secret, and whether there is one.
func (f *File) Secret() ([]byte, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Secret == nil {
		return nil, false
	}
	secret, _ := base64.StdEncoding.DecodeString(f.doc.Secret.Value)
	return secret, true
}

// KeepSecret keeps the server's first secret.
func (f *File) KeepSecret(secret []byte, since time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Secret != nil {
		return domain.ErrSecretExists
	}
	if len(secret) != secretBytes {
		return errors.New("the server's secret is 32 bytes")
	}
	return f.change(func(doc *document) {
		doc.Secret = &secretRecord{Value: base64.StdEncoding.EncodeToString(secret), Since: since.UTC()}
	})
}

// Matches are the ids the owner typed, the first typed first.
func (f *File) Matches() []domain.Match {
	f.mu.Lock()
	defer f.mu.Unlock()
	matches := make([]domain.Match, 0, len(f.doc.Matches))
	for _, record := range f.doc.Matches {
		m, _ := record.match()
		matches = append(matches, m)
	}
	return matches
}

// KeepMatch keeps an id the owner typed, in the place of one for the same
// folder and path.
func (f *File) KeepMatch(m domain.Match) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Matches, func(r matchRecord) bool { return r.Folder == m.Folder && r.Path == m.Path })
	if at < 0 && len(f.doc.Matches) >= domain.MaxMatches {
		return domain.ErrTooManyMatches
	}
	return f.change(func(doc *document) {
		doc.Matches = slices.Clone(doc.Matches)
		if at < 0 {
			doc.Matches = append(doc.Matches, matchRecordOf(m))
		} else {
			doc.Matches[at] = matchRecordOf(m)
		}
	})
}

// ForgetMatch takes an id the owner typed out.
func (f *File) ForgetMatch(folder, path string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Matches, func(r matchRecord) bool { return r.Folder == folder && r.Path == path })
	if at < 0 {
		return domain.ErrNoSuchMatch
	}
	return f.change(func(doc *document) {
		doc.Matches = slices.Delete(slices.Clone(doc.Matches), at, at+1)
	})
}

// Files are the file plugins the owner approved, the first approved first.
func (f *File) Files() []domain.FilePlugin {
	f.mu.Lock()
	defer f.mu.Unlock()
	files := make([]domain.FilePlugin, 0, len(f.doc.Files))
	for _, record := range f.doc.Files {
		file, _ := record.file()
		files = append(files, file)
	}
	return files
}

// KeepFile keeps a file plugin, in the place of one of the same name.
func (f *File) KeepFile(file domain.FilePlugin) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Files, func(r fileRecord) bool { return r.Name == file.Name })
	if at < 0 && len(f.doc.Files) >= domain.FilePluginsMost {
		return domain.ErrTooManyFiles
	}
	return f.change(func(doc *document) {
		doc.Files = slices.Clone(doc.Files)
		if at < 0 {
			doc.Files = append(doc.Files, fileRecordOf(file))
		} else {
			doc.Files[at] = fileRecordOf(file)
		}
	})
}

// ForgetFile takes a file plugin out, and out of what every guest sees.
func (f *File) ForgetFile(name string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Files, func(r fileRecord) bool { return r.Name == name })
	if at < 0 {
		return domain.ErrNoSuchFilePlugin
	}
	// A service plugin of the same name is another thing, and a guest who
	// sees it goes on seeing it.
	shared := slices.ContainsFunc(f.doc.Plugins, func(p pluginRecord) bool { return p.Name == name })
	return f.change(func(doc *document) {
		doc.Files = slices.Delete(slices.Clone(doc.Files), at, at+1)
		if shared {
			return
		}
		doc.Guests = slices.Clone(doc.Guests)
		for i := range doc.Guests {
			doc.Guests[i].Plugins = slices.DeleteFunc(slices.Clone(doc.Guests[i].Plugins), func(p string) bool { return p == name })
		}
	})
}

// Folders are the collection's folders the owner named at the page, the
// first named first.
func (f *File) Folders() []domain.NamedFolder {
	f.mu.Lock()
	defer f.mu.Unlock()
	folders := make([]domain.NamedFolder, 0, len(f.doc.Folders))
	for _, record := range f.doc.Folders {
		folder, _ := record.folder()
		folders = append(folders, folder)
	}
	return folders
}

// KeepFolder keeps one more folder of the collection.
func (f *File) KeepFolder(folder domain.NamedFolder) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if slices.ContainsFunc(f.doc.Folders, func(r folderRecord) bool { return r.Folder == folder.Folder }) {
		return domain.ErrFolderNamed
	}
	if len(f.doc.Folders) >= domain.MaxCollectionFolders {
		return domain.ErrTooManyFolders
	}
	return f.change(func(doc *document) {
		doc.Folders = append(slices.Clone(doc.Folders), folderRecord{Folder: folder.Folder, Since: folder.Since.UTC()})
	})
}

// ForgetFolder takes a folder of the collection out.
func (f *File) ForgetFolder(folder string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Folders, func(r folderRecord) bool { return r.Folder == folder })
	if at < 0 {
		return domain.ErrNoSuchFolder
	}
	return f.change(func(doc *document) {
		// The last one out leaves no list of none behind.
		if doc.Folders = slices.Delete(slices.Clone(doc.Folders), at, at+1); len(doc.Folders) == 0 {
			doc.Folders = nil
		}
	})
}

// ServerName is the name the owner gave the server, and whether one was
// given.
func (f *File) ServerName() (string, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Name == nil {
		return "", false
	}
	return f.doc.Name.Name, true
}

// KeepServerName keeps the name the owner gave the server, in the place of
// the one before.
func (f *File) KeepServerName(name string, since time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.change(func(doc *document) {
		doc.Name = &nameRecord{Name: name, Since: since.UTC()}
	})
}

// UpdateChoice is what the owner chose of the updates, and whether they
// chose.
func (f *File) UpdateChoice() (domain.UpdateChoice, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Updates == nil {
		return domain.UpdateChoice{}, false
	}
	choice, chosen, _ := f.doc.Updates.choice()
	return choice, chosen
}

// KeepUpdateChoice keeps what the owner chose of the updates, in the place
// of what they chose before.
func (f *File) KeepUpdateChoice(choice domain.UpdateChoice, since time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.change(func(doc *document) {
		next := updatesRecord{}
		if doc.Updates != nil {
			next = *doc.Updates
		}
		next.Check, next.Channel, next.Fetch, next.Since = string(choice.Check), string(choice.Channel), string(choice.Fetch), since.UTC()
		next.Install = string(choice.Install)
		doc.Updates = &next
	})
}

// UpdateTried is the version the server last said by itself be installed,
// and when.
func (f *File) UpdateTried() domain.InstallTry {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Updates == nil {
		return domain.InstallTry{}
	}
	try, _ := f.doc.Updates.tried()
	return try
}

// KeepUpdateTried keeps it, in the place of the one before.
func (f *File) KeepUpdateTried(try domain.InstallTry) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.change(func(doc *document) {
		next := updatesRecord{}
		if doc.Updates != nil {
			next = *doc.Updates
		}
		next.Tried = nil
		if !try.IsNone() {
			next.Tried = &triedRecord{Version: try.Version.String(), At: try.At.UTC()}
		}
		doc.Updates = &next
	})
}

// UpdatesHeld is the newest list of each kind that was held.
func (f *File) UpdatesHeld() (stable, beta domain.HeldRelease) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Updates == nil {
		return domain.HeldRelease{}, domain.HeldRelease{}
	}
	stable, beta, _ = f.doc.Updates.held()
	return stable, beta
}

// KeepUpdatesHeld keeps the newest list of each kind that was held, in the
// place of those before.
func (f *File) KeepUpdatesHeld(stable, beta domain.HeldRelease) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.change(func(doc *document) {
		next := updatesRecord{}
		if doc.Updates != nil {
			next = *doc.Updates
		}
		next.Stable, next.Beta = heldOf(stable), heldOf(beta)
		doc.Updates = &next
	})
}

// change writes the records as they would be, and holds them so only once
// the file is in place.
func (f *File) change(apply func(*document)) error {
	next := f.doc
	apply(&next)
	if err := f.write(next); err != nil {
		return err
	}
	f.doc = next
	return nil
}

func (f *File) read() error {
	file, err := os.Open(filepath.Join(f.dir, fileName))
	if errors.Is(err, fs.ErrNotExist) {
		return nil
	}
	if err != nil {
		return fmt.Errorf("%w: %v", ErrUnreadable, err)
	}
	defer file.Close()
	data, err := io.ReadAll(io.LimitReader(file, maxBytes+1))
	if err != nil {
		return fmt.Errorf("%w: %v", ErrUnreadable, err)
	}
	if len(data) > maxBytes {
		return fmt.Errorf("%w: it is larger than %d bytes", ErrUnreadable, maxBytes)
	}
	var doc document
	if err := json.Unmarshal(data, &doc, json.RejectUnknownMembers(true)); err != nil {
		return fmt.Errorf("%w: %v", ErrUnreadable, err)
	}
	if doc.Version != version {
		return fmt.Errorf("%w: it is of version %d and this server reads version %d", ErrUnreadable, doc.Version, version)
	}
	if doc.Owner != nil && doc.Owner.Password == "" {
		return fmt.Errorf("%w: its owner has no password", ErrUnreadable)
	}
	if doc.Key != nil {
		if private, err := base64.StdEncoding.DecodeString(doc.Key.Private); err != nil || len(private) == 0 {
			return fmt.Errorf("%w: its key cannot be read", ErrUnreadable)
		}
	}
	if len(doc.Devices) > domain.MaxDevices {
		return fmt.Errorf("%w: it has more than %d devices", ErrUnreadable, domain.MaxDevices)
	}
	seen := map[string]bool{}
	for _, record := range doc.Devices {
		if _, err := record.device(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if seen[record.ID] {
			return fmt.Errorf("%w: two devices with one id", ErrUnreadable)
		}
		seen[record.ID] = true
	}
	if err := doc.readGuests(); err != nil {
		return fmt.Errorf("%w: %v", ErrUnreadable, err)
	}
	if err := doc.readProfiles(); err != nil {
		return fmt.Errorf("%w: %v", ErrUnreadable, err)
	}
	if len(doc.Plugins) > domain.MaxPlugins {
		return fmt.Errorf("%w: it has more than %d plugins", ErrUnreadable, domain.MaxPlugins)
	}
	named := map[string]bool{}
	for _, record := range doc.Plugins {
		if _, err := record.plugin(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if named[record.Name] {
			return fmt.Errorf("%w: two plugins with one name", ErrUnreadable)
		}
		named[record.Name] = true
	}
	if doc.Secret != nil {
		if secret, err := base64.StdEncoding.DecodeString(doc.Secret.Value); err != nil || len(secret) != secretBytes {
			return fmt.Errorf("%w: its secret cannot be read", ErrUnreadable)
		}
	}
	if len(doc.Matches) > domain.MaxMatches {
		return fmt.Errorf("%w: it has more than %d typed ids", ErrUnreadable, domain.MaxMatches)
	}
	typed := map[[2]string]bool{}
	for _, record := range doc.Matches {
		if _, err := record.match(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if typed[[2]string{record.Folder, record.Path}] {
			return fmt.Errorf("%w: two typed ids for one file", ErrUnreadable)
		}
		typed[[2]string{record.Folder, record.Path}] = true
	}
	if len(doc.Files) > domain.FilePluginsMost {
		return fmt.Errorf("%w: it has more than %d file plugins", ErrUnreadable, domain.FilePluginsMost)
	}
	filed := map[string]bool{}
	for _, record := range doc.Files {
		if _, err := record.file(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if filed[record.Name] {
			return fmt.Errorf("%w: two file plugins with one name", ErrUnreadable)
		}
		filed[record.Name] = true
	}
	if len(doc.Folders) > domain.MaxCollectionFolders {
		return fmt.Errorf("%w: it has more than %d folders of the collection", ErrUnreadable, domain.MaxCollectionFolders)
	}
	foldered := map[string]bool{}
	for _, record := range doc.Folders {
		if _, err := record.folder(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if foldered[record.Folder] {
			return fmt.Errorf("%w: one folder of the collection twice", ErrUnreadable)
		}
		foldered[record.Folder] = true
	}
	if doc.Name != nil {
		if _, err := doc.Name.name(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
	}
	if doc.Catalogue != nil {
		if _, err := doc.Catalogue.key(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
	}
	if doc.Updates != nil {
		if _, _, err := doc.Updates.choice(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if _, _, err := doc.Updates.held(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
		if _, err := doc.Updates.tried(); err != nil {
			return fmt.Errorf("%w: %v", ErrUnreadable, err)
		}
	}
	f.doc = doc
	return nil
}

func (f *File) write(doc document) error {
	var out bytes.Buffer
	if err := json.MarshalWrite(&out, doc, jsontext.WithIndent("  ")); err != nil {
		return err
	}
	out.WriteByte('\n')
	// Nothing is written that would not be read: a file larger than is
	// read would be a server that does not start again.
	if out.Len() > maxBytes {
		return domain.ErrRecordsFull
	}
	return putInPlace(f.dir, fileName, tempPrefix, out.Bytes())
}

// putInPlace writes a file whole: to a new file beside it, forced to the
// disk, then put in the old one's place, so that the file is at any moment
// what it was before or what it is after.
func putInPlace(dir, name, tempPrefix string, data []byte) error {
	temp, err := os.CreateTemp(dir, tempPrefix+"*")
	if err != nil {
		return err
	}
	left := temp.Name()
	done := false
	defer func() {
		if !done {
			temp.Close()
			os.Remove(left)
		}
	}()
	if _, err := temp.Write(data); err != nil {
		return err
	}
	if err := temp.Sync(); err != nil {
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	if err := replaceFile(left, filepath.Join(dir, name)); err != nil {
		return err
	}
	done = true
	return syncFolder(dir)
}

// removeLeftovers takes away what a write that did not finish left behind.
func (f *File) removeLeftovers() {
	leftovers, _ := filepath.Glob(filepath.Join(f.dir, tempPrefix+"*"))
	for _, name := range leftovers {
		os.Remove(name)
	}
}
