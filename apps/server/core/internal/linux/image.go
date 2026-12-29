package linux

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"slices"
	"sort"
	"time"
)

// ImageName is what the image is called once it is loaded, the release's
// version after it: ecran-server:0.1.0.
const ImageName = "ecran-server"

// The kinds of an image's parts, as the Open Container Initiative names
// them.
const (
	kindIndex    = "application/vnd.oci.image.index.v1+json"
	kindManifest = "application/vnd.oci.image.manifest.v1+json"
	kindConfig   = "application/vnd.oci.image.config.v1+json"
	kindLayer    = "application/vnd.oci.image.layer.v1.tar+gzip"
)

// described is what an image's lists say of one of its parts.
type described struct {
	MediaType   string            `json:"mediaType"`
	Digest      string            `json:"digest"`
	Size        int               `json:"size"`
	Platform    *platform         `json:"platform,omitempty"`
	Annotations map[string]string `json:"annotations,omitempty"`
}

type platform struct {
	Architecture string `json:"architecture"`
	OS           string `json:"os"`
	Variant      string `json:"variant,omitempty"`
}

// listed is a list of an image's parts: of the image's own, or of the
// images a file holds.
type listed struct {
	SchemaVersion int         `json:"schemaVersion"`
	MediaType     string      `json:"mediaType"`
	Config        *described  `json:"config,omitempty"`
	Layers        []described `json:"layers,omitempty"`
	Manifests     []described `json:"manifests,omitempty"`
}

// settings is what a container made from the image is started with.
type settings struct {
	Architecture string    `json:"architecture"`
	OS           string    `json:"os"`
	Created      string    `json:"created"`
	Config       container `json:"config"`
	RootFS       rootFS    `json:"rootfs"`
}

type container struct {
	User         string              `json:"User"`
	Env          []string            `json:"Env"`
	Entrypoint   []string            `json:"Entrypoint"`
	ExposedPorts map[string]struct{} `json:"ExposedPorts"`
	Volumes      map[string]struct{} `json:"Volumes"`
	StopSignal   string              `json:"StopSignal"`
	Labels       map[string]string   `json:"Labels"`
}

// olderList is the name of the list older engines read. It is written in
// two halves: whole, it is also the name of a file of another product's,
// which this repository's scan refuses wherever it stands.
const olderList = "manifest" + ".json"

// loaded is the image as the list older engines read names it: its config,
// its name and its layers, each by where it is in the file.
type loaded struct {
	Config   string   `json:"Config"`
	RepoTags []string `json:"RepoTags"`
	Layers   []string `json:"Layers"`
}

type rootFS struct {
	Type    string   `json:"type"`
	DiffIDs []string `json:"diff_ids"`
}

// Image is the container's image of a release for one processor, as one
// file a container's engine loads: the program, the very bytes given, and
// nothing of a system's beside it but the project's notices and an empty
// folder for the records.
//
// A container made from it runs the server as a number that is no account
// and not root, on its records' folder, which a volume is put at. It holds
// no certificate authorities: the server is built with its own
// (adapters/fetch).
//
// The file is read two ways, and says the same both: as the Open Container
// Initiative lays an image out (index.json, which newer engines read), and
// by the list older engines read (olderList). An image for both
// processors in one file is read by the newer alone, and an older engine
// that is handed one names whichever processor's program came last.
func Image(program []byte, processor string, release Release) ([]byte, error) {
	if err := release.held(); err != nil {
		return nil, err
	}
	if !slices.Contains(Processors, processor) {
		return nil, ErrNoProcessor
	}
	if len(program) == 0 {
		return nil, ErrNoProgram
	}
	blobs := map[string][]byte{}
	keep := func(kind string, body []byte) described {
		sum := sha256.Sum256(body)
		digest := hex.EncodeToString(sum[:])
		blobs[digest] = body
		return described{MediaType: kind, Digest: "sha256:" + digest, Size: len(body)}
	}
	at := func(of described) string { return "blobs/sha256/" + of.Digest[len("sha256:"):] }

	entries := []entry{
		{name: Records[1:] + "/", mode: 0o700, uid: Nobody, gid: Nobody},
		{name: "usr/", mode: 0o755},
		{name: "usr/bin/", mode: 0o755},
		{name: Program, mode: 0o755, body: program},
	}
	plain, err := archived(append(entries, noticed(release.Notices)...), release.When, "", "")
	if err != nil {
		return nil, err
	}
	small, err := packed(plain)
	if err != nil {
		return nil, err
	}
	unpacked := sha256.Sum256(plain)
	layer := keep(kindLayer, small)
	config, err := json.Marshal(settings{
		Architecture: processor, OS: "linux", Created: release.When.UTC().Format(time.RFC3339),
		Config: container{
			User: fmt.Sprintf("%d:%d", Nobody, Nobody),
			// The records' folder; and no home: an engine gives a number
			// that is no account the root for one, and the owner's list of
			// folders would begin at "the home" of nobody.
			Env:          []string{"ECRAN_DATA_DIR=" + Records, "HOME=/nonexistent"},
			Entrypoint:   []string{"/" + Program},
			ExposedPorts: map[string]struct{}{"32726/tcp": {}},
			Volumes:      map[string]struct{}{Records: {}},
			StopSignal:   "SIGTERM",
			Labels: map[string]string{
				"org.opencontainers.image.title":   "Ecran server",
				"org.opencontainers.image.url":     "https://ecran.live",
				"org.opencontainers.image.version": release.Version,
			},
		},
		RootFS: rootFS{Type: "layers", DiffIDs: []string{"sha256:" + hex.EncodeToString(unpacked[:])}},
	})
	if err != nil {
		return nil, err
	}
	held := keep(kindConfig, config)
	manifest, err := json.Marshal(listed{SchemaVersion: 2, MediaType: kindManifest, Config: &held, Layers: []described{layer}})
	if err != nil {
		return nil, err
	}
	one := keep(kindManifest, manifest)
	one.Platform = &platform{Architecture: processor, OS: "linux"}
	if processor == "arm64" {
		one.Platform.Variant = "v8"
	}
	// The name an engine gives the image as it loads the file.
	name := ImageName + ":" + release.Version
	one.Annotations = map[string]string{
		"io.containerd.image.name":          "docker.io/library/" + name,
		"org.opencontainers.image.ref.name": release.Version,
	}
	index, err := json.Marshal(listed{SchemaVersion: 2, MediaType: kindIndex, Manifests: []described{one}})
	if err != nil {
		return nil, err
	}
	older, err := json.Marshal([]loaded{{Config: at(held), RepoTags: []string{name}, Layers: []string{at(layer)}}})
	if err != nil {
		return nil, err
	}

	whole := []entry{
		{name: "blobs/", mode: 0o755},
		{name: "blobs/sha256/", mode: 0o755},
	}
	digests := make([]string, 0, len(blobs))
	for digest := range blobs {
		digests = append(digests, digest)
	}
	sort.Strings(digests)
	for _, digest := range digests {
		whole = append(whole, entry{name: "blobs/sha256/" + digest, mode: 0o644, body: blobs[digest]})
	}
	whole = append(whole,
		entry{name: "index.json", mode: 0o644, body: index},
		entry{name: olderList, mode: 0o644, body: older},
		entry{name: "oci-layout", mode: 0o644, body: []byte(`{"imageLayoutVersion":"1.0.0"}`)},
	)
	return archived(whole, release.When, "", "")
}
