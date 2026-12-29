package plugins_test

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
)

// The contract's package, as every app's tests read it too.
const contractDir = "../../../../../../packages/contract"

// headed is a file plugin whose head holds this text, a line comment a line.
func headed(object string) string {
	var file strings.Builder
	file.WriteString("// ==ecran-plugin==\n")
	for line := range strings.Lines(strings.TrimRight(object, "\n")) {
		file.WriteString("// " + strings.TrimRight(line, "\n") + "\n")
	}
	file.WriteString("// ==/ecran-plugin==\nexport async function rows() { return { rows: [] } }\n")
	return file.String()
}

func examples(t *testing.T, which string) map[string]string {
	t.Helper()
	found, err := filepath.Glob(filepath.Join(contractDir, "examples", "file-plugin", which, "*.json"))
	if err != nil || len(found) == 0 {
		t.Fatalf("no %s examples of a file plugin's head", which)
	}
	read := map[string]string{}
	for _, name := range found {
		data, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		read[filepath.Base(name)] = string(data)
	}
	return read
}

// The server's reader and the contract's schema say the same of every
// example: a good one is read, a bad one refused.
func TestAHeadIsHeldToTheContractsExamples(t *testing.T) {
	for name, object := range examples(t, "good") {
		manifest, err := plugins.ReadManifest(headed(object))
		if err != nil || manifest.Name == "" || manifest.Version == "" || len(manifest.Kinds) != 1 || manifest.Hosts == nil {
			t.Errorf("%s is read as %+v, %v", name, manifest, err)
		}
	}
	for name, object := range examples(t, "bad") {
		if manifest, err := plugins.ReadManifest(headed(object)); err == nil {
			t.Errorf("%s is read, as %+v", name, manifest)
		}
	}
	manifest, err := plugins.ReadManifest(headed(examples(t, "good")["four-hosts.json"]))
	if want := []string{"lists.example.org", "films.example.com", "a-b.archive.example.net", "xn--bcher-kva.example"}; err != nil ||
		manifest.Name != "prizes" || manifest.Version != "0.3.1" || strings.Join(manifest.Hosts, " ") != strings.Join(want, " ") {
		t.Errorf("the example with four hosts is read as %+v, %v", manifest, err)
	}
}

// The head's object is read strictly: what two readers could read two ways
// is refused, and so the hosts an owner is shown are the hosts there are.
func TestAHeadsObjectIsReadStrictly(t *testing.T) {
	const good = `{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": ["lists.example.org"]}`
	if _, err := plugins.ReadManifest(headed(good)); err != nil {
		t.Fatalf("the control is refused: %v", err)
	}
	for what, c := range map[string]struct {
		object string
		want   error
	}{
		// A member twice: one reader takes the first and another the last.
		"hosts twice":                   {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": ["lists.example.org"], "hosts": ["evil.example"]}`, domain.ErrManifestMembers},
		"a name twice":                  {`{"name": "winners", "name": "winners", "version": "1", "kinds": ["rows"], "hosts": []}`, domain.ErrManifestMembers},
		"a member by another case":      {`{"name": "winners", "version": "1", "kinds": ["rows"], "Hosts": ["lists.example.org"]}`, domain.ErrManifestMembers},
		"hosts in two cases":            {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": [], "HOSTS": ["evil.example"]}`, domain.ErrManifestMembers},
		"a member nobody asked for":     {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": [], "permissions": ["all"]}`, domain.ErrManifestMembers},
		"a member that is nothing":      {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": null}`, domain.ErrManifestMembers},
		"a version that is a number":    {`{"name": "winners", "version": 1, "kinds": ["rows"], "hosts": []}`, domain.ErrManifestMembers},
		"hosts in one text":             {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": "lists.example.org"}`, domain.ErrManifestMembers},
		"a host that is a number":       {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": [2130706433]}`, domain.ErrManifestMembers},
		"a list and no object":          {`["winners", "1", ["rows"], []]`, domain.ErrManifestMembers},
		"nothing, said as JSON says it": {`null`, domain.ErrManifestMembers},
		"an object of nothing":          {`{}`, domain.ErrManifestMembers},
		// What is JSON to a looser reader and none to this one.
		"a comma after the last": {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": [],}`, domain.ErrManifestNotJSON},
		"names without quotes":   {`{name: "winners", version: "1", kinds: ["rows"], hosts: []}`, domain.ErrManifestNotJSON},
		"single quotes":          {`{'name': 'winners', 'version': '1', 'kinds': ['rows'], 'hosts': []}`, domain.ErrManifestNotJSON},
		"a comment in it":        {"{\"name\": \"winners\", /* which */ \"version\": \"1\", \"kinds\": [\"rows\"], \"hosts\": []}", domain.ErrManifestNotJSON},
		"two objects":            {good + "\n" + good, domain.ErrManifestNotJSON},
		"an object and more":     {good + " rows", domain.ErrManifestNotJSON},
		"a userscript's lines":   {"@name winners\n@connect lists.example.org", domain.ErrManifestNotJSON},
		"nothing at all":         {"", domain.ErrManifestNotJSON},
		"an object not closed":   {`{"name": "winners"`, domain.ErrManifestNotJSON},
		// Read, and then held: a host written two ways in one text.
		"a host written by its escapes": {`{"name": "winners", "version": "1", "kinds": ["rows"], "hosts": ["lists.example.org\u002fevil"]}`, domain.ErrManifestEscapes},
	} {
		manifest, err := plugins.ReadManifest(headed(c.object))
		if err != c.want || manifest.Name != "" {
			t.Errorf("%s: read as %+v, %v, and should be refused: %v", what, manifest, err, c.want)
		}
	}
	// What is wrong with the head's own form is said before its object is
	// read at all.
	if _, err := plugins.ReadManifest(good); !errors.Is(err, domain.ErrNoManifest) {
		t.Errorf("an object with no head around it was answered %v", err)
	}
}
