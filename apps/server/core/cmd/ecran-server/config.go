package main

import (
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"time"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/web"
)

// defaultListen is every address of the machine, on the server's own port.
const defaultListen = ":32726"

// config is what the server is told by whoever runs it.
type config struct {
	// dataDir is the folder the records are kept in. It has no default:
	// the server is told where, and does not make the folder.
	dataDir string
	// listen is the address the server listens on.
	listen string
	// name is what the server is called, where whoever starts it says so:
	// it then rules, and the owner's page gives none. announce is whether
	// the server is announced on the home's network.
	name     string
	announce bool
	// home is the home of the account the server runs as, where the system
	// says one: the owner's walk through the machine's folders begins there.
	home string
	// origins are the names the server is reached by, each with its scheme.
	origins web.Origins
	// callers is where the operator's proxy connects from, and from where
	// beside the home the owner's pages are answered.
	callers web.Callers
	// plugins are the service plugins named, in the order named, each with
	// its key.
	plugins []domain.NamedPlugin
	// collection are the collection's folders, in the order named, where
	// whoever starts the server names them: they then rule, and the owner's
	// page names none. every is how often the folders are read, or 0 for
	// only at the start and at the owner's word.
	collection []string
	every      time.Duration
	// files is whether the server takes file plugins.
	files bool
	// updates is whether the server asks the update feed if a newer
	// version of it is out.
	updates bool
	// catalogue is whether the server asks the catalogue's source, with
	// the key its owner gives at the page.
	catalogue bool
	// installedBy is what installs a newer version of the server here,
	// where what started it said so: the server then fetches a release's
	// file for it.
	installedBy domain.InstalledBy
}

// readConfig reads the server's variables. Nothing else in the server reads
// the environment.
func readConfig(getenv func(string) string) (config, error) {
	cfg := config{
		dataDir: getenv("ECRAN_DATA_DIR"),
		listen:  getenv("ECRAN_LISTEN"),
		home:    readHome(getenv),
	}
	if cfg.dataDir == "" {
		return config{}, errors.New("ECRAN_DATA_DIR is not set: name the folder the server keeps its records in")
	}
	if cfg.listen == "" {
		cfg.listen = defaultListen
	}
	if given := getenv("ECRAN_NAME"); given != "" {
		name, err := domain.ReadServerName(given)
		if err != nil {
			return config{}, fmt.Errorf("ECRAN_NAME: %q: %v", given, err)
		}
		cfg.name = name
	}
	switch given := getenv("ECRAN_ANNOUNCE"); given {
	case "":
		cfg.announce = true
	case "off":
	default:
		return config{}, fmt.Errorf("ECRAN_ANNOUNCE: %q is not off, the one word it takes", given)
	}
	origins, err := web.ParseOrigins(getenv("ECRAN_ORIGINS"))
	if err != nil {
		return config{}, errors.New("ECRAN_ORIGINS: " + err.Error())
	}
	cfg.origins = origins
	if cfg.callers, err = readCallers(getenv("ECRAN_PROXY"), getenv("ECRAN_OWNER_FROM"), getenv("ECRAN_PLAIN_PAGES"), origins); err != nil {
		return config{}, err
	}
	cfg.plugins, err = readPlugins(getenv("ECRAN_PLUGINS"), getenv("ECRAN_PLUGIN_KEYS"))
	if err != nil {
		return config{}, err
	}
	if cfg.collection, err = readFolders(getenv("ECRAN_COLLECTION")); err != nil {
		return config{}, err
	}
	if cfg.every, err = readEvery(getenv("ECRAN_COLLECTION_EVERY_S")); err != nil {
		return config{}, err
	}
	switch given := getenv("ECRAN_FILE_PLUGINS"); given {
	case "":
		cfg.files = true
	case "off":
	default:
		return config{}, fmt.Errorf("ECRAN_FILE_PLUGINS: %q is not off, the one word it takes", given)
	}
	switch given := getenv("ECRAN_UPDATES"); given {
	case "":
		cfg.updates = true
	case "off":
	default:
		return config{}, fmt.Errorf("ECRAN_UPDATES: %q is not off, the one word it takes", given)
	}
	switch given := getenv("ECRAN_CATALOGUE"); given {
	case "":
		cfg.catalogue = true
	case "off":
	default:
		return config{}, fmt.Errorf("ECRAN_CATALOGUE: %q is not off, the one word it takes", given)
	}
	if cfg.installedBy, err = readInstalledBy(getenv("ECRAN_INSTALLED_BY"), runtime.GOOS, runtime.GOARCH); err != nil {
		return config{}, err
	}
	return cfg, nil
}

// readInstalledBy reads what installs a newer version of the server here:
// the word of the app that started it, which is a release's setup on
// Windows, and on a Mac the app in a release's image, or that app saying
// that it cannot install where it is. Nobody who runs the server at a
// terminal says it: the server would fetch a file that nothing installs.
func readInstalledBy(given, system, processor string) (domain.InstalledBy, error) {
	if given == "" {
		return domain.InstalledBy{}, nil
	}
	by, ok := domain.ReadInstalledBy(given, system, processor)
	if !ok {
		return domain.InstalledBy{}, fmt.Errorf("ECRAN_INSTALLED_BY: %q: %v (it is said by the app that starts the server: setup on Windows, image or hand on a Mac)", given, domain.ErrNotAnInstaller)
	}
	return by, nil
}

// readCallers reads where the proxy connects from, from where else the
// owner's pages are answered, and whether they are answered in plain HTTP to
// another machine. A name given with https:// says that a proxy
// holds its certificate: the server does not start until it is told where
// that proxy connects from, since it would otherwise have to take anybody
// who says the name for it.
func readCallers(proxy, ownerFrom, plainPages string, origins web.Origins) (web.Callers, error) {
	callers, err := web.ParseCallers(proxy, ownerFrom, plainPages)
	if err != nil {
		return web.Callers{}, err
	}
	if names := origins.Encrypted(); len(names) > 0 && !callers.HaveProxy() {
		return web.Callers{}, fmt.Errorf("ECRAN_PROXY is not set: %s is reached through a proxy that holds its certificate, so name where that proxy connects from, as in 127.0.0.1 for one on this machine",
			names[0])
	}
	return callers, nil
}

// readHome is the home of the account the server runs as, by the variable
// the system itself sets for it: a whole path, or nothing.
func readHome(getenv func(string) string) string {
	variable := "HOME"
	if runtime.GOOS == "windows" {
		variable = "USERPROFILE"
	}
	home := getenv(variable)
	if !filepath.IsAbs(home) {
		return ""
	}
	return filepath.Clean(home)
}

// readFolders reads the collection's folders: whole paths, with the
// system's separator of paths between two (":", ";" on Windows). A folder
// need not be there at the start: a drive may be mounted later.
func readFolders(list string) ([]string, error) {
	var folders []string
	for _, folder := range filepath.SplitList(list) {
		folder = strings.TrimSpace(folder)
		if folder == "" {
			continue
		}
		if !filepath.IsAbs(folder) || len(folder) > domain.CollectionFolderMost {
			return nil, fmt.Errorf("ECRAN_COLLECTION: %q is not a whole path of a folder, as in /srv/films", folder)
		}
		folder = filepath.Clean(folder)
		if slices.Contains(folders, folder) {
			return nil, fmt.Errorf("ECRAN_COLLECTION: %s is named twice", folder)
		}
		if len(folders) == domain.MaxCollectionFolders {
			return nil, fmt.Errorf("ECRAN_COLLECTION: at most %d folders", domain.MaxCollectionFolders)
		}
		folders = append(folders, folder)
	}
	return folders, nil
}

// readEvery reads how often the folders are read: seconds, or "off".
func readEvery(given string) (time.Duration, error) {
	switch given {
	case "":
		return domain.CollectionEvery, nil
	case "off":
		return 0, nil
	}
	seconds, err := strconv.Atoi(given)
	every := time.Duration(seconds) * time.Second
	if err != nil || every < domain.CollectionEveryLeast || every > 7*24*time.Hour {
		return 0, fmt.Errorf("ECRAN_COLLECTION_EVERY_S: %q is not how often the folders are read: seconds, from %d to a week's, or off",
			given, int(domain.CollectionEveryLeast.Seconds()))
	}
	return every, nil
}

// keyFileMaxBytes bounds what is read of a key's file.
const keyFileMaxBytes = 4 << 10

// readPlugins reads the plugins the operator named, "name=address" with a
// comma between two, and each one's key: the file of its name in the keys'
// folder.
func readPlugins(list, keys string) ([]domain.NamedPlugin, error) {
	var plugins []domain.NamedPlugin
	for entry := range strings.SplitSeq(list, ",") {
		entry = strings.TrimSpace(entry)
		if entry == "" {
			continue
		}
		name, address, found := strings.Cut(entry, "=")
		if !found {
			return nil, fmt.Errorf("ECRAN_PLUGINS: %q is not a plugin: write its name, =, and its address, as in media=http://127.0.0.1:32727", entry)
		}
		named, err := domain.ReadPluginName(strings.TrimSpace(name))
		if err != nil {
			return nil, fmt.Errorf("ECRAN_PLUGINS: %q: %v", name, err)
		}
		at, err := domain.ReadPluginAddress(strings.TrimSpace(address))
		if err != nil {
			return nil, fmt.Errorf("ECRAN_PLUGINS: %s: %v", named, err)
		}
		for _, other := range plugins {
			if other.Name == named {
				return nil, fmt.Errorf("ECRAN_PLUGINS: %s is named twice", named)
			}
		}
		if len(plugins) == domain.MaxPlugins {
			return nil, fmt.Errorf("ECRAN_PLUGINS: at most %d plugins", domain.MaxPlugins)
		}
		plugins = append(plugins, domain.NamedPlugin{Name: named, Address: at})
	}
	if len(plugins) == 0 {
		return nil, nil
	}
	if keys == "" {
		return nil, errors.New("ECRAN_PLUGIN_KEYS is not set: name the folder of the plugins' keys, a file a plugin, named as the plugin")
	}
	for i := range plugins {
		key, err := readKey(filepath.Join(keys, plugins[i].Name))
		if err != nil {
			return nil, fmt.Errorf("ECRAN_PLUGIN_KEYS: the key of %s: %v", plugins[i].Name, err)
		}
		plugins[i].Key = key
	}
	return plugins, nil
}

func readKey(path string) (string, error) {
	file, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer file.Close()
	kept, err := io.ReadAll(io.LimitReader(file, keyFileMaxBytes))
	if err != nil {
		return "", err
	}
	return domain.ReadPluginKey(kept)
}
