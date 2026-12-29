package contract

// What the server asks a service plugin, and what it reads of the answers.
// These are the plugin's side of the contract (plugin-openapi.json); a
// plugin's answer is read into them and copied, member by member, into the
// server's own.

// PluginAbout is what a plugin says it is.
type PluginAbout struct {
	Name    string `json:"name"`
	Version string `json:"version,omitzero"`
	// Kinds are the kinds it answers: "versions", "skip", "started", "rows".
	Kinds []string `json:"kinds"`
}

// PluginDevice is what a plugin is told of the device that asks.
type PluginDevice struct {
	// Mark is the device's, made for this plugin alone.
	Mark string `json:"mark"`
	// Address is where the device's request came from.
	Address string `json:"address"`
	// Player is the word for what the device runs.
	Player string `json:"player,omitzero"`
}

// PluginVersionsAsk is the server asking a plugin what there is to play.
type PluginVersionsAsk struct {
	Title  Title        `json:"title"`
	Device PluginDevice `json:"device"`
	// MayDownload is whether the plugin may start a download to answer.
	MayDownload bool `json:"mayDownload"`
}

// PluginVersions is a plugin's answer.
type PluginVersions struct {
	Versions []PluginVersion `json:"versions"`
}

// PluginVersion is one thing a plugin says there is to play. Path is where on
// the plugin it plays from: the server seals it into the version's
// reference and never shows it to a device.
type PluginVersion struct {
	Path    string   `json:"path"`
	Label   string   `json:"label"`
	Source  string   `json:"source,omitzero"`
	File    *File    `json:"file,omitzero"`
	Video   *Video   `json:"video,omitzero"`
	Audio   []string `json:"audio,omitzero"`
	Dubbed  bool     `json:"dubbed,omitzero"`
	Holders *int     `json:"holders,omitzero"`
}

// PluginPlayAsk is the server asking a plugin about one of its versions, or
// telling it that one began to play.
type PluginPlayAsk struct {
	Title  Title        `json:"title"`
	Path   string       `json:"path"`
	Device PluginDevice `json:"device"`
}

// PluginRowsAsk is the server asking a plugin for its rows.
type PluginRowsAsk struct {
	Device PluginDevice `json:"device"`
}

// PluginRows is a plugin's answer: the same rows as a device is told, each
// with an id of the plugin's own.
type PluginRows struct {
	Rows []Row `json:"rows"`
}
