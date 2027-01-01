package linux

import (
	"archive/tar"
	"bytes"
	"compress/gzip"
	"crypto/md5"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"testing"
	"time"
)

// A release of the tests' own: its time is no time of any machine's.
var of = Release{
	Version: "0.1.0",
	When:    time.Unix(1790000000, 0),
	Notices: []Notice{
		{Name: "NOTICE", Text: []byte("a notice\n")},
		{Name: "LICENSE", Text: []byte("a licence\n")},
	},
}

var programs = map[string][]byte{
	"amd64": []byte("a program for one processor\n"),
	"arm64": []byte("a program for the other, of another length\n"),
}

// filed is one file or folder as an archive holds it.
type filed struct {
	head *tar.Header
	body []byte
}

// unarchived reads a tar file whole.
func unarchived(t *testing.T, plain []byte) []filed {
	t.Helper()
	var all []filed
	r := tar.NewReader(bytes.NewReader(plain))
	for {
		head, err := r.Next()
		if err == io.EOF {
			return all
		}
		if err != nil {
			t.Fatal(err)
		}
		body, err := io.ReadAll(r)
		if err != nil {
			t.Fatal(err)
		}
		all = append(all, filed{head, body})
	}
}

// unpacked takes gzip's off, and holds its head to saying nothing.
func unpacked(t *testing.T, small []byte) []byte {
	t.Helper()
	r, err := gzip.NewReader(bytes.NewReader(small))
	if err != nil {
		t.Fatal(err)
	}
	if !r.ModTime.IsZero() || r.Name != "" || r.Comment != "" {
		t.Fatalf("gzip's head says something of where or when it was written: %+v", r.Header)
	}
	plain, err := io.ReadAll(r)
	if err != nil {
		t.Fatal(err)
	}
	return plain
}

// member is one of the three files a package is.
type member struct {
	name string
	when int64
	body []byte
}

// members reads a package as an archive of ar's.
func members(t *testing.T, deb []byte) []member {
	t.Helper()
	if !bytes.HasPrefix(deb, []byte(arHead)) {
		t.Fatal("a package begins as an archive of ar's does")
	}
	var all []member
	for rest := deb[len(arHead):]; len(rest) > 0; {
		if len(rest) < 60 || string(rest[58:60]) != "`\n" {
			t.Fatalf("no head of a member where one is due: %q", rest[:min(60, len(rest))])
		}
		when, err := strconv.ParseInt(strings.TrimSpace(string(rest[16:28])), 10, 64)
		if err != nil {
			t.Fatal(err)
		}
		size, err := strconv.Atoi(strings.TrimSpace(string(rest[48:58])))
		if err != nil || len(rest) < 60+size {
			t.Fatalf("a member's length: %v", err)
		}
		if owners, mode := strings.Fields(string(rest[28:48])), strings.TrimSpace(string(rest[40:48])); len(owners) != 3 || owners[0] != "0" || owners[1] != "0" || mode != "100644" {
			t.Fatalf("a member's owner and mode: %q", rest[28:48])
		}
		all = append(all, member{strings.TrimSpace(string(rest[:16])), when, rest[60 : 60+size]})
		rest = rest[60+size:]
		if size%2 == 1 {
			if len(rest) == 0 || rest[0] != '\n' {
				t.Fatal("a member of an odd length is followed by a line's end")
			}
			rest = rest[1:]
		}
	}
	return all
}

func debOf(t *testing.T, processor string) []byte {
	t.Helper()
	deb, err := Deb(programs[processor], processor, of)
	if err != nil {
		t.Fatal(err)
	}
	return deb
}

// The package is the three files dpkg reads, in their order, and every name
// in them is written as dpkg's own tool writes one: a first try that wrote
// them otherwise was read by nothing.
func TestAPackageIsWrittenAsDpkgWritesOne(t *testing.T) {
	all := members(t, debOf(t, "arm64"))
	if len(all) != 3 || all[0].name != "debian-binary" || all[1].name != "control.tar.gz" || all[2].name != "data.tar.gz" {
		t.Fatalf("a package is debian-binary, control.tar.gz and data.tar.gz, in that order: %v", len(all))
	}
	if string(all[0].body) != "2.0\n" {
		t.Fatalf("the line that says what the file is: %q", all[0].body)
	}
	for _, one := range all {
		if one.when != of.When.Unix() {
			t.Fatalf("%s carries the time %d, and the release's is %d", one.name, one.when, of.When.Unix())
		}
	}
	for _, one := range all[1:] {
		entries := unarchived(t, unpacked(t, one.body))
		if len(entries) == 0 || entries[0].head.Name != "./" || entries[0].head.Typeflag != tar.TypeDir {
			t.Fatalf("%s begins with the root, \"./\"", one.name)
		}
		seen := map[string]bool{"./": true}
		for _, e := range entries[1:] {
			name := e.head.Name
			if !strings.HasPrefix(name, "./") || strings.Contains(name, "//") || strings.Contains(name, "..") {
				t.Fatalf("%s names %q: every name begins \"./\"", one.name, name)
			}
			inside := strings.TrimSuffix(name, "/")
			if !seen[inside[:strings.LastIndex(inside, "/")+1]] {
				t.Fatalf("%s names %q before the folder it is in", one.name, name)
			}
			seen[name] = true
			if e.head.Uid != 0 || e.head.Gid != 0 || e.head.Uname != "root" || e.head.Gname != "root" {
				t.Fatalf("%s: %q is owned by %d %q", one.name, name, e.head.Uid, e.head.Uname)
			}
			if !e.head.ModTime.Equal(of.When) {
				t.Fatalf("%s: %q carries the time %v", one.name, name, e.head.ModTime)
			}
			if folder := strings.HasSuffix(name, "/"); folder != (e.head.Typeflag == tar.TypeDir) || (!folder && e.head.Typeflag != tar.TypeReg) {
				t.Fatalf("%s: %q is neither a folder nor a plain file", one.name, name)
			}
		}
	}
}

// The program in the package is the very bytes it was given, which are a
// line of the release's list themselves; and the unit, the scripts and the
// notices are there.
func TestThePackagesProgramIsTheOneItWasGiven(t *testing.T) {
	all := members(t, debOf(t, "amd64"))
	want := map[string]struct {
		body []byte
		mode int64
	}{
		"./" + Program:             {programs["amd64"], 0o755},
		"./" + Unit:                {UnitText(), 0o644},
		"./" + Notices + "LICENSE": {[]byte("a licence\n"), 0o644},
		"./" + Notices + "NOTICE":  {[]byte("a notice\n"), 0o644},
		"./postinst":               {Script("postinst"), 0o755},
		"./prerm":                  {Script("prerm"), 0o755},
		"./postrm":                 {Script("postrm"), 0o755},
	}
	for _, one := range all[1:] {
		for _, e := range unarchived(t, unpacked(t, one.body)) {
			w, ok := want[e.head.Name]
			if !ok {
				continue
			}
			if !bytes.Equal(e.body, w.body) || e.head.Mode != w.mode {
				t.Fatalf("%s is not what it was given, or its mode is %o", e.head.Name, e.head.Mode)
			}
			delete(want, e.head.Name)
		}
	}
	if len(want) != 0 {
		t.Fatalf("not in the package: %v", want)
	}
}

// What the package says of itself is what it is: its name, its version, its
// processor, and a sum for every file it holds.
func TestWhatAPackageSaysOfItselfIsSo(t *testing.T) {
	all := members(t, debOf(t, "arm64"))
	head := map[string][]byte{}
	for _, e := range unarchived(t, unpacked(t, all[1].body)) {
		head[e.head.Name] = e.body
	}
	for _, line := range []string{"Package: ecran-server\n", "Version: 0.1.0\n", "Architecture: arm64\n", "Depends: adduser\n"} {
		if !bytes.Contains(head["./control"], []byte(line)) {
			t.Fatalf("the package does not say %q:\n%s", line, head["./control"])
		}
	}
	sums := map[string]string{}
	for _, line := range strings.Split(strings.TrimSuffix(string(head["./md5sums"]), "\n"), "\n") {
		sum, name, ok := strings.Cut(line, "  ")
		if !ok {
			t.Fatalf("a line of the sums: %q", line)
		}
		sums[name] = sum
	}
	files := 0
	for _, e := range unarchived(t, unpacked(t, all[2].body)) {
		if e.head.Typeflag != tar.TypeReg {
			continue
		}
		files++
		sum := md5.Sum(e.body)
		if sums[strings.TrimPrefix(e.head.Name, "./")] != hex.EncodeToString(sum[:]) {
			t.Fatalf("the sum of %s is not its file's", e.head.Name)
		}
	}
	if files != len(sums) || files < 5 {
		t.Fatalf("%d files and %d sums", files, len(sums))
	}
}

// Written again, a package and an image are the same bytes: it is what lets
// a second machine hold a release's list. And each is its own release's and
// its own processor's.
func TestWrittenAgainTheFilesAreTheSameBytes(t *testing.T) {
	if !bytes.Equal(debOf(t, "arm64"), debOf(t, "arm64")) {
		t.Fatal("the same package written twice differs")
	}
	if bytes.Equal(debOf(t, "arm64"), debOf(t, "amd64")) {
		t.Fatal("two processors' packages are the same")
	}
	later := of
	later.When = of.When.Add(time.Second)
	other, err := Deb(programs["arm64"], "arm64", later)
	if err != nil || bytes.Equal(other, debOf(t, "arm64")) {
		t.Fatalf("a package of another commit's time is the same: %v", err)
	}
	// The notices in another order are the same files.
	turned := of
	turned.Notices = []Notice{of.Notices[1], of.Notices[0]}
	again, err := Deb(programs["arm64"], "arm64", turned)
	if err != nil || !bytes.Equal(again, debOf(t, "arm64")) {
		t.Fatalf("the order the notices came in is in the package: %v", err)
	}
	one, err := Image(programs["arm64"], "arm64", of)
	if err != nil {
		t.Fatal(err)
	}
	two, err := Image(programs["arm64"], "arm64", turned)
	if err != nil || !bytes.Equal(one, two) {
		t.Fatalf("the same image written twice differs: %v", err)
	}
	other, err = Image(programs["amd64"], "amd64", of)
	if err != nil || bytes.Equal(one, other) {
		t.Fatalf("two processors' images are the same: %v", err)
	}
}

// A beta's package says its version with a tilde, which the system's own
// tools sort before the stable release's; its image is tagged with the
// version as it stands.
func TestABetasPackageIsOlderThanItsStableRelease(t *testing.T) {
	for written, want := range map[string]string{"0.1.0": "0.1.0", "0.1.0-beta.1": "0.1.0~beta.1", "12.0.3-beta.40": "12.0.3~beta.40"} {
		if got := DebVersion(written); got != want {
			t.Errorf("%q in a package: %q", written, got)
		}
	}
	beta := of
	beta.Version = "0.1.0-beta.1"
	deb, err := Deb(programs["arm64"], "arm64", beta)
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range unarchived(t, unpacked(t, members(t, deb)[1].body)) {
		if e.head.Name == "./control" && !bytes.Contains(e.body, []byte("\nVersion: 0.1.0~beta.1\n")) {
			t.Fatalf("a beta's package says:\n%s", e.body)
		}
	}
	if _, err := Image(programs["arm64"], "arm64", beta); err != nil {
		t.Fatalf("a beta's image: %v", err)
	}
	// By the system's own tool, where there is one.
	if dpkg, err := exec.LookPath("dpkg"); err == nil {
		if err := exec.Command(dpkg, "--compare-versions", DebVersion("0.1.0-beta.2"), "lt", "0.1.0").Run(); err != nil {
			t.Errorf("dpkg does not sort a beta before its stable release: %v", err)
		}
		if err := exec.Command(dpkg, "--compare-versions", DebVersion("0.1.0-beta.2"), "gt", DebVersion("0.1.0-beta.1")).Run(); err != nil {
			t.Errorf("dpkg does not sort a beta after the one before it: %v", err)
		}
		if err := exec.Command(dpkg, "--compare-versions", "0.1.0-beta.2", "lt", "0.1.0").Run(); err == nil {
			t.Error("dpkg sorts a beta written with a hyphen before its stable release: the tilde is for nothing")
		}
	}
}

// What is no release has no package and no image.
func TestWhatIsNoReleaseIsNeitherFile(t *testing.T) {
	for _, version := range []string{"", "0.0.0", "1.0", "v0.1.0", "0.1.0\n", "0.1.0-rc.1", "0.1.0-beta.0", "0.0.0-beta.1", "0.1.0~beta.1"} {
		no := of
		no.Version = version
		if _, err := Deb(programs["arm64"], "arm64", no); !errors.Is(err, ErrNoVersion) {
			t.Fatalf("a package of version %q: %v", version, err)
		}
		if _, err := Image(programs["arm64"], "arm64", no); !errors.Is(err, ErrNoVersion) {
			t.Fatalf("an image of version %q: %v", version, err)
		}
	}
	for _, processor := range []string{"", "arm", "386", "all"} {
		if _, err := Deb(programs["arm64"], processor, of); !errors.Is(err, ErrNoProcessor) {
			t.Fatalf("a package for %q: %v", processor, err)
		}
		if _, err := Image(programs["arm64"], processor, of); !errors.Is(err, ErrNoProcessor) {
			t.Fatalf("an image for %q: %v", processor, err)
		}
	}
	if _, err := Deb(nil, "arm64", of); !errors.Is(err, ErrNoProgram) {
		t.Fatalf("a package of no program: %v", err)
	}
	if _, err := Image(nil, "arm64", of); !errors.Is(err, ErrNoProgram) {
		t.Fatalf("an image of no program: %v", err)
	}
	named := of
	named.Notices = []Notice{{Name: "../../etc/passwd", Text: []byte("x")}}
	if _, err := Deb(programs["arm64"], "arm64", named); err == nil {
		t.Fatal("a notice whose name leads out of its folder was taken")
	}
}

// dpkg's own tool reads the package, where there is one: a writer of the
// project's own is held to the reader every machine installs with.
func TestDpkgReadsThePackage(t *testing.T) {
	dpkg, err := exec.LookPath("dpkg-deb")
	if err != nil {
		t.Skip("no dpkg-deb on this machine: the CI's Linux has one")
	}
	name := filepath.Join(t.TempDir(), "ecran-server-0.1.0-linux-arm64.deb")
	if err := os.WriteFile(name, debOf(t, "arm64"), 0o600); err != nil {
		t.Fatal(err)
	}
	said, err := exec.Command(dpkg, "--field", name, "Package", "Version", "Architecture").CombinedOutput()
	if err != nil || string(said) != "Package: ecran-server\nVersion: 0.1.0\nArchitecture: arm64\n" {
		t.Fatalf("dpkg-deb --field: %v\n%s", err, said)
	}
	said, err = exec.Command(dpkg, "--contents", name).CombinedOutput()
	if err != nil {
		t.Fatalf("dpkg-deb --contents: %v\n%s", err, said)
	}
	for _, want := range []string{"-rwxr-xr-x root/root", " ./" + Program + "\n", " ./" + Unit + "\n", " ./" + Notices + "copyright\n"} {
		if !strings.Contains(string(said), want) {
			t.Fatalf("dpkg-deb --contents does not say %q:\n%s", want, said)
		}
	}
	into := t.TempDir()
	if said, err := exec.Command(dpkg, "--control", name, into).CombinedOutput(); err != nil {
		t.Fatalf("dpkg-deb --control: %v\n%s", err, said)
	}
	for _, script := range []string{"postinst", "prerm", "postrm"} {
		info, err := os.Stat(filepath.Join(into, script))
		if err != nil || info.Mode().Perm()&0o100 == 0 {
			t.Fatalf("dpkg-deb took %s out as a file that is not run: %v", script, err)
		}
	}
}

// blob is one part of an image, by its digest, held to that digest.
func blob(t *testing.T, parts map[string][]byte, of described) []byte {
	t.Helper()
	body, ok := parts["blobs/sha256/"+strings.TrimPrefix(of.Digest, "sha256:")]
	if !ok {
		t.Fatalf("the image names %s and does not hold it", of.Digest)
	}
	if sum := sha256.Sum256(body); "sha256:"+hex.EncodeToString(sum[:]) != of.Digest || len(body) != of.Size {
		t.Fatalf("%s is not the bytes under its name, or not %d of them", of.Digest, of.Size)
	}
	return body
}

// imageOf is a processor's image, and its files by their names.
func imageOf(t *testing.T, processor string) map[string][]byte {
	t.Helper()
	whole, err := Image(programs[processor], processor, of)
	if err != nil {
		t.Fatal(err)
	}
	parts := map[string][]byte{}
	for _, e := range unarchived(t, whole) {
		parts[e.head.Name] = e.body
		if !e.head.ModTime.Equal(of.When) || e.head.Uid != 0 {
			t.Fatalf("%s carries the time %v or an owner", e.head.Name, e.head.ModTime)
		}
	}
	return parts
}

// configOf is the image's config and its one layer unpacked, each found
// through the list newer engines read and held to its digest on the way.
func configOf(t *testing.T, parts map[string][]byte, processor string) (settings, described, described, []byte) {
	t.Helper()
	var top listed
	if err := json.Unmarshal(parts["index.json"], &top); err != nil || len(top.Manifests) != 1 {
		t.Fatalf("the list names one image: %v", err)
	}
	one := top.Manifests[0]
	if one.Platform == nil || one.Platform.Architecture != processor || one.Platform.OS != "linux" {
		t.Fatalf("the image is for %+v", one.Platform)
	}
	if name := one.Annotations["io.containerd.image.name"]; name != "docker.io/library/ecran-server:0.1.0" {
		t.Fatalf("the image is loaded under the name %q", name)
	}
	var manifest listed
	if err := json.Unmarshal(blob(t, parts, one), &manifest); err != nil || manifest.Config == nil || len(manifest.Layers) != 1 {
		t.Fatalf("one config and one layer: %v", err)
	}
	var config settings
	if err := json.Unmarshal(blob(t, parts, *manifest.Config), &config); err != nil {
		t.Fatal(err)
	}
	return config, *manifest.Config, manifest.Layers[0], unpacked(t, blob(t, parts, manifest.Layers[0]))
}

// The image is what its own lists say: every part is there under its digest
// and is that digest's bytes, the layer is the one its config names, and the
// program in it is the one given.
func TestTheImageIsWhatItsListsSay(t *testing.T) {
	for _, processor := range Processors {
		parts := imageOf(t, processor)
		if string(parts["oci-layout"]) != `{"imageLayoutVersion":"1.0.0"}` {
			t.Fatalf("the file that says what the folder is: %q", parts["oci-layout"])
		}
		config, _, _, plain := configOf(t, parts, processor)
		if sum := sha256.Sum256(plain); len(config.RootFS.DiffIDs) != 1 || config.RootFS.DiffIDs[0] != "sha256:"+hex.EncodeToString(sum[:]) {
			t.Fatalf("%s: the layer is not the one its config names", processor)
		}
		if config.Architecture != processor || config.OS != "linux" {
			t.Fatalf("%s: the config says %s/%s", processor, config.OS, config.Architecture)
		}
		found := false
		for _, e := range unarchived(t, plain) {
			switch e.head.Name {
			case Program:
				found = bytes.Equal(e.body, programs[processor]) && e.head.Mode == 0o755 && e.head.Uid == 0
			case Records[1:] + "/":
				if e.head.Uid != Nobody || e.head.Gid != Nobody || e.head.Mode != 0o700 {
					t.Fatalf("%s: the records' folder is %d's, mode %o", processor, e.head.Uid, e.head.Mode)
				}
			default:
				if e.head.Uid != 0 || e.head.Gid != 0 {
					t.Fatalf("%s: %s is owned by %d", processor, e.head.Name, e.head.Uid)
				}
			}
		}
		if !found {
			t.Fatalf("%s: the program in the image is not the one given for it", processor)
		}
	}
}

// An older engine reads another list of the same file. It names the same
// config and the same layer, each where it is in the file, and the same
// name: the two ways to read an image never say two things.
func TestTheListOlderEnginesReadSaysTheSame(t *testing.T) {
	parts := imageOf(t, "amd64")
	_, config, layer, _ := configOf(t, parts, "amd64")
	var older []loaded
	if err := json.Unmarshal(parts[olderList], &older); err != nil || len(older) != 1 {
		t.Fatalf("the older list names one image: %v\n%s", err, parts[olderList])
	}
	at := func(of described) string { return "blobs/sha256/" + strings.TrimPrefix(of.Digest, "sha256:") }
	one := older[0]
	if one.Config != at(config) || len(one.Layers) != 1 || one.Layers[0] != at(layer) {
		t.Fatalf("the older list names %s and %v, the newer %s and %s", one.Config, one.Layers, at(config), at(layer))
	}
	if len(one.RepoTags) != 1 || one.RepoTags[0] != "ecran-server:0.1.0" {
		t.Fatalf("the older list names the image %v", one.RepoTags)
	}
	if _, ok := parts[one.Config]; !ok {
		t.Fatal("the older list names a config that is not in the file")
	}
}

// A container made from the image runs the server as a number that is no
// account and not root, on its records' folder, and is told no home.
func TestTheImagesServerIsNotRoot(t *testing.T) {
	for _, processor := range Processors {
		config, _, _, _ := configOf(t, imageOf(t, processor), processor)
		if config.Config.User != fmt.Sprintf("%d:%d", Nobody, Nobody) || Nobody == 0 {
			t.Fatalf("a container is run as %q", config.Config.User)
		}
		if len(config.Config.Entrypoint) != 1 || config.Config.Entrypoint[0] != "/"+Program {
			t.Fatalf("a container runs %q", config.Config.Entrypoint)
		}
		if got := strings.Join(config.Config.Env, " "); got != "ECRAN_DATA_DIR=/records HOME=/nonexistent" {
			t.Fatalf("a container's server is told %q", got)
		}
		if _, ok := config.Config.Volumes[Records]; !ok || len(config.Config.Volumes) != 1 {
			t.Fatalf("the records' folder is no volume: %v", config.Config.Volumes)
		}
	}
}

// settingsOf are the unit's lines that set something, without its comments.
func settingsOf(unit []byte) map[string]bool {
	set := map[string]bool{}
	for _, line := range strings.Split(string(unit), "\n") {
		if line = strings.TrimSpace(line); line != "" && !strings.HasPrefix(line, "#") {
			set[line] = true
		}
	}
	return set
}

// The service is given the least: an account of its own, one folder to
// write, no way to more rights. Each line here is a safeguard of the unit's,
// and the unit without it is not the one the docs describe.
func TestTheUnitGivesTheServiceTheLeast(t *testing.T) {
	set := settingsOf(UnitText())
	for _, line := range []string{
		"User=ecran-server",
		"Group=ecran-server",
		"StateDirectory=ecran-server",
		"StateDirectoryMode=0700",
		"Environment=ECRAN_DATA_DIR=%S/ecran-server",
		"ExecStart=/" + Program,
		"NoNewPrivileges=yes",
		"CapabilityBoundingSet=",
		"AmbientCapabilities=",
		"ProtectSystem=strict",
		"PrivateTmp=yes",
		"PrivateDevices=yes",
		"ProtectKernelTunables=yes",
		"ProtectKernelModules=yes",
		"ProtectControlGroups=yes",
		"RestrictNamespaces=yes",
		"RestrictSUIDSGID=yes",
		"MemoryDenyWriteExecute=yes",
		"SystemCallFilter=@system-service",
		"RestrictAddressFamilies=AF_INET AF_INET6 AF_NETLINK",
		"UMask=0077",
		"RestartPreventExitStatus=1",
		"WantedBy=multi-user.target",
	} {
		if !set[line] {
			t.Errorf("the unit does not say %q", line)
		}
	}
	// A home is not hidden from the server: films are kept in one. And the
	// server is told one variable, its records' folder: everything else is
	// its owner's to say at the page, or in a file of their own.
	variables := 0
	for line := range set {
		if strings.HasPrefix(line, "ProtectHome=") {
			t.Errorf("the unit says %q: a film in somebody's home could not be read", line)
		}
		if strings.HasPrefix(line, "Environment=") {
			variables++
		}
	}
	if variables != 1 {
		t.Errorf("the unit sets %d variables", variables)
	}
}

// The package's scripts are scripts a shell reads, and none ends lines as
// another system does: either would be a package that installs nothing.
func TestThePackagesScriptsAreRead(t *testing.T) {
	for _, name := range []string{"postinst", "prerm", "postrm"} {
		script := Script(name)
		if !bytes.HasPrefix(script, []byte("#!/bin/sh\n")) || bytes.Contains(script, []byte("\r")) {
			t.Fatalf("%s does not begin as a script, or ends a line as Windows does", name)
		}
		if !bytes.Contains(script, []byte("\nset -e\n")) {
			t.Fatalf("%s goes on after a step that failed", name)
		}
		if runtime.GOOS == "windows" {
			continue
		}
		sh, err := exec.LookPath("sh")
		if err != nil {
			continue
		}
		check := exec.Command(sh, "-n")
		check.Stdin = bytes.NewReader(script)
		if said, err := check.CombinedOutput(); err != nil {
			t.Fatalf("a shell does not read %s: %v\n%s", name, err, said)
		}
	}
	if bytes.Contains(UnitText(), []byte("\r")) {
		t.Fatal("the unit ends a line as Windows does")
	}
}

// The image a registry is handed is the two files' own parts and one list
// over them: each processor's image is named there by the digest it has in
// its own file, every part of both is there unchanged, and the digest said
// is the list's. Whatever order the files come in, the same bytes.
func TestTheImageForARegistryIsTheTwoFilesOwnParts(t *testing.T) {
	files := map[string][]byte{}
	for _, processor := range Processors {
		whole, err := Image(programs[processor], processor, of)
		if err != nil {
			t.Fatal(err)
		}
		files[processor] = whole
	}
	file, digest, err := Together(files["arm64"], files["amd64"])
	if err != nil {
		t.Fatal(err)
	}
	turned, again, err := Together(files["amd64"], files["arm64"])
	if err != nil || !bytes.Equal(file, turned) || digest != again {
		t.Fatalf("the files in another order are another image: %v", err)
	}
	parts := map[string][]byte{}
	for _, e := range unarchived(t, file) {
		parts[e.head.Name] = e.body
		if !e.head.ModTime.Equal(of.When) || e.head.Uid != 0 {
			t.Fatalf("%s carries the time %v or an owner", e.head.Name, e.head.ModTime)
		}
	}
	var top listed
	if err := json.Unmarshal(parts["index.json"], &top); err != nil || len(top.Manifests) != 1 {
		t.Fatalf("the file names one image: %v", err)
	}
	if top.Manifests[0].Digest != digest || top.Manifests[0].MediaType != kindIndex || top.Manifests[0].Annotations["org.opencontainers.image.ref.name"] != "0.1.0" {
		t.Fatalf("the file names %+v, and the digest said is %s", top.Manifests[0], digest)
	}
	var both listed
	if err := json.Unmarshal(blob(t, parts, top.Manifests[0]), &both); err != nil || len(both.Manifests) != len(Processors) {
		t.Fatalf("the list names an image a processor: %v", err)
	}
	for i, processor := range Processors {
		own := imageOf(t, processor)
		var index listed
		if err := json.Unmarshal(own["index.json"], &index); err != nil {
			t.Fatal(err)
		}
		one := both.Manifests[i]
		if one.Digest != index.Manifests[0].Digest || one.Platform == nil || one.Platform.Architecture != processor || one.Platform.OS != "linux" {
			t.Fatalf("%s is named %+v, and its own file says %s", processor, one, index.Manifests[0].Digest)
		}
		for name, body := range own {
			if strings.HasPrefix(name, "blobs/sha256/") && !bytes.Equal(parts[name], body) {
				t.Fatalf("%s of the image for %s is not in the file as it was", name, processor)
			}
		}
	}
}

// What is not a release's two images is put together into nothing: one
// processor twice, one file alone, two versions, a part that was changed.
func TestWhatIsNotAReleasesTwoImagesIsNotPutTogether(t *testing.T) {
	arm, _ := Image(programs["arm64"], "arm64", of)
	amd, _ := Image(programs["amd64"], "amd64", of)
	newer := of
	newer.Version = "0.2.0"
	other, _ := Image(programs["amd64"], "amd64", newer)
	changed := bytes.Replace(bytes.Clone(amd), []byte(`"architecture":"amd64"`), []byte(`"architecture":"amd65"`), 1)
	if bytes.Equal(changed, amd) {
		t.Fatal("the test changed nothing")
	}
	for name, images := range map[string][][]byte{
		"one processor twice": {arm, arm},
		"one file":            {arm},
		"two versions":        {arm, other},
		"a part changed":      {arm, changed},
		"no image":            {arm, []byte("nothing of the kind")},
	} {
		if _, _, err := Together(images...); !errors.Is(err, ErrNotTogether) {
			t.Errorf("%s: put together, or refused as %v", name, err)
		}
	}
}
