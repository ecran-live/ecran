package contract

// FileManifest is what a file plugin says it is, at its head: the object
// between the head's two lines. Each member is there or it is not: one that
// is not is not taken for an empty one.
type FileManifest struct {
	// Name is what the file is called.
	Name *string `json:"name"`
	// Version is the file's own word for which it is.
	Version *string `json:"version"`
	// Kinds are the kinds it answers: "rows".
	Kinds *[]string `json:"kinds"`
	// Hosts are the hosts it wants to fetch from.
	Hosts *[]string `json:"hosts"`
}
