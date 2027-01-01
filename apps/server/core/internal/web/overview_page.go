package web

import (
	"cmp"
	"slices"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's first page: what asks for them, the server at a glance, and
// a little of each page behind the ways. Everything on it is what an act
// answered the moment the page was asked; the page decides nothing, and
// what plays is the count's own, kept nowhere.

// overviewRows is how many of a list the first page shows; the rest is on
// the list's own page.
const overviewRows = 4

// overviewView is the server as its first page draws it.
type overviewView struct {
	// Self is the server itself: its name, how it is found, its records.
	Self selfView
	// Playing are the plays that flow now.
	Playing []acts.NowPlaying
	// Devices are the devices used last, DevicesAll how many are paired and
	// DevicesOfGuests how many of those are a guest's.
	Devices                     []domain.Device
	DevicesAll, DevicesOfGuests int
	// Guests are the guests, and GuestsAll how many there are.
	Guests    []guestView
	GuestsAll int
	// Collection is the collection; Films, Series and Episodes what its
	// folders hold with an id, and Unknown how many titles have none.
	Collection                       acts.CollectionState
	Films, Series, Episodes, Unknown int
	// Plugins are the service plugins and Files the file plugins; PluginsOn
	// and FilesKept how many of each there are to ask, and Failing the names
	// of those whose last ask went wrong.
	Plugins   []acts.PluginState
	Files     []fileView
	FilesOn   bool
	PluginsOn int
	FilesKept int
	Failing   []string
	// NothingToPlay: no folder is named and no plugin is on. NoDevice: none
	// is paired. While either is so, the page says what to do first.
	NothingToPlay, NoDevice bool
}

// overviewOf asks each act what the first page shows. The owner is signed
// in, or the page would not be drawn: an act that refuses leaves its part
// empty.
func (s *Server) overviewOf(c *call, state acts.ServerState) overviewView {
	v := overviewView{Self: selfOf(state, s.clock.Now(), 0), FilesOn: s.files.On()}
	v.Playing, _ = s.devices.Playing(c.token)

	devices, _ := s.devices.All(c.token)
	v.DevicesAll = len(devices)
	for _, device := range devices {
		if device.Guest != "" {
			v.DevicesOfGuests++
		}
	}
	// The day a device was last used is all the server keeps of its use:
	// the one used last comes first, one never used after the rest. A copy
	// is put in that order: the list may be its keeper's own.
	devices = slices.Clone(devices)
	slices.SortStableFunc(devices, func(a, b domain.Device) int { return cmp.Compare(b.Used, a.Used) })
	v.Devices = devices[:min(len(devices), overviewRows)]

	guests, _ := s.guests.All(c.token)
	v.GuestsAll = len(guests)
	for _, guest := range guests[:min(len(guests), overviewRows)] {
		v.Guests = append(v.Guests, s.viewOf(guest, devices))
	}

	v.Collection, _ = s.collection.State(c.token)
	for _, folder := range v.Collection.Folders {
		v.Films, v.Series, v.Episodes = v.Films+folder.Films, v.Series+folder.Series, v.Episodes+folder.Episodes
	}
	v.Unknown = len(v.Collection.Unknown) + v.Collection.More

	v.Plugins, _ = s.plugins.All(c.token)
	for _, plugin := range v.Plugins {
		if plugin.On != nil {
			v.PluginsOn++
			if plugin.Failed != nil {
				v.Failing = append(v.Failing, plugin.Name)
			}
		}
	}
	v.Files, _ = s.filesOf(c)
	for _, file := range v.Files {
		if v.FilesOn && !file.Shadowed {
			v.FilesKept++
			if file.Why != "" {
				v.Failing = append(v.Failing, file.Name)
			}
		}
	}

	v.NothingToPlay = !v.Collection.Named && v.PluginsOn == 0 && v.FilesKept == 0
	v.NoDevice = v.DevicesAll == 0
	return v
}
