package linux

import (
	"archive/tar"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"slices"
	"sort"
	"strings"
	"time"
)

// ErrNotTogether is what Together says of files that are not a release's
// images, a processor each: one that is not an image as Image writes it, a
// part that is not the bytes under its name, a processor twice or another
// version.
var ErrNotTogether = errors.New("these are not the images of one release, a processor each, as they were written")

// imageMost is the most of one image that is read: a program is some tens
// of megabytes.
const imageMost = 1 << 30

// Together is a release's images, a processor each, as the one image a
// registry is handed under the release's version: the parts of each,
// unchanged, and over them a list that names each image by its digest and
// its processor. It returns the file, laid out as the Open Container
// Initiative lays an image out, and the digest of that list, which is what a
// registry says the image is.
//
// Nothing is made here but the list: what a machine pulls for its processor
// is, part for part, what is in the file of the release's own list for that
// processor. And the list is written one way, from the files alone, so that
// anybody who has the release's two files writes the same digest.
func Together(images ...[]byte) (file []byte, digest string, err error) {
	if len(images) != len(Processors) {
		return nil, "", ErrNotTogether
	}
	blobs := map[string][]byte{}
	var ones []described
	var version string
	var when time.Time
	for _, image := range images {
		parts, stamped, err := imageParts(image)
		if err != nil {
			return nil, "", err
		}
		var top listed
		if err := json.Unmarshal(parts["index.json"], &top); err != nil || top.MediaType != kindIndex || len(top.Manifests) != 1 {
			return nil, "", ErrNotTogether
		}
		one := top.Manifests[0]
		said := one.Annotations["org.opencontainers.image.ref.name"]
		if one.MediaType != kindManifest || one.Platform == nil || one.Platform.OS != "linux" || said == "" {
			return nil, "", ErrNotTogether
		}
		if version == "" {
			version, when = said, stamped
		}
		if said != version || !stamped.Equal(when) {
			return nil, "", ErrNotTogether
		}
		for name, body := range parts {
			hash, isBlob := strings.CutPrefix(name, "blobs/sha256/")
			if !isBlob || hash == "" {
				continue
			}
			if sum := sha256.Sum256(body); hex.EncodeToString(sum[:]) != hash {
				return nil, "", ErrNotTogether
			}
			blobs[hash] = body
		}
		if body, ok := blobs[strings.TrimPrefix(one.Digest, "sha256:")]; !ok || len(body) != one.Size {
			return nil, "", ErrNotTogether
		}
		ones = append(ones, described{MediaType: one.MediaType, Digest: one.Digest, Size: one.Size, Platform: one.Platform})
	}
	// In the order of the processors' names, whatever order the files came
	// in; and each processor once.
	slices.SortFunc(ones, func(a, b described) int { return strings.Compare(a.Platform.Architecture, b.Platform.Architecture) })
	for i, processor := range Processors {
		if ones[i].Platform.Architecture != processor {
			return nil, "", ErrNotTogether
		}
	}
	both, err := json.Marshal(listed{SchemaVersion: 2, MediaType: kindIndex, Manifests: ones})
	if err != nil {
		return nil, "", err
	}
	sum := sha256.Sum256(both)
	hash := hex.EncodeToString(sum[:])
	blobs[hash] = both
	index, err := json.Marshal(listed{SchemaVersion: 2, MediaType: kindIndex, Manifests: []described{{
		MediaType: kindIndex, Digest: "sha256:" + hash, Size: len(both),
		Annotations: map[string]string{"org.opencontainers.image.ref.name": version},
	}}})
	if err != nil {
		return nil, "", err
	}

	whole := []entry{
		{name: "blobs/", mode: 0o755},
		{name: "blobs/sha256/", mode: 0o755},
	}
	hashes := make([]string, 0, len(blobs))
	for hash := range blobs {
		hashes = append(hashes, hash)
	}
	sort.Strings(hashes)
	for _, hash := range hashes {
		whole = append(whole, entry{name: "blobs/sha256/" + hash, mode: 0o644, body: blobs[hash]})
	}
	whole = append(whole,
		entry{name: "index.json", mode: 0o644, body: index},
		entry{name: "oci-layout", mode: 0o644, body: []byte(`{"imageLayoutVersion":"1.0.0"}`)},
	)
	file, err = archived(whole, when, "", "")
	if err != nil {
		return nil, "", err
	}
	return file, "sha256:" + hash, nil
}

// imageParts is an image's files by their names, and the time they carry,
// which is the commit's.
func imageParts(image []byte) (map[string][]byte, time.Time, error) {
	parts := map[string][]byte{}
	var when time.Time
	r := tar.NewReader(io.LimitReader(bytes.NewReader(image), imageMost))
	for {
		head, err := r.Next()
		if err == io.EOF {
			break
		}
		if err != nil {
			return nil, when, ErrNotTogether
		}
		if when.IsZero() {
			when = head.ModTime
		}
		if head.Typeflag != tar.TypeReg {
			continue
		}
		body, err := io.ReadAll(r)
		if err != nil {
			return nil, when, ErrNotTogether
		}
		parts[head.Name] = body
	}
	if when.IsZero() {
		return nil, when, ErrNotTogether
	}
	return parts, when, nil
}
