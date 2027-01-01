package main

import (
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// The release's workflow is what makes a release, with every signature and
// nobody asked (docs/spec/releases.md, "How a release is made"). What it
// must not come to do by a careless line is held here to its text: which
// job is handed which secret, what starts it, and what a run by hand signs.

// jobsOf is the workflow's jobs, each with its own lines.
func jobsOf(t *testing.T) (whole string, jobs map[string]string) {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", ".github", "workflows", "release.yml"))
	if err != nil {
		t.Fatal(err)
	}
	whole = strings.ReplaceAll(string(text), "\r\n", "\n")
	_, after, found := strings.Cut(whole, "\njobs:\n")
	if !found {
		t.Fatal("the workflow has no jobs")
	}
	jobs = map[string]string{}
	name := ""
	for _, line := range strings.Split(after, "\n") {
		if begins := regexp.MustCompile(`^  ([a-z][a-z-]*):$`).FindStringSubmatch(line); begins != nil {
			name = begins[1]
			continue
		}
		if name != "" {
			jobs[name] += line + "\n"
		}
	}
	return whole, jobs
}

func TestAJobOfTheReleasesIsHandedItsOwnSecretsAndNoOther(t *testing.T) {
	_, jobs := jobsOf(t)
	// A secret, and the jobs that may name it: the one that says whether it
	// is there, and the one that signs with it.
	theirs := map[string][]string{
		"RELEASE_KEY":                {"ready", "sign"},
		"AZURE_TENANT_ID":            {"ready", "windows"},
		"AZURE_CLIENT_ID":            {"ready", "windows"},
		"AZURE_CLIENT_SECRET":        {"ready", "windows"},
		"AZURE_SIGNING_ENDPOINT":     {"ready", "windows"},
		"AZURE_SIGNING_ACCOUNT":      {"ready", "windows"},
		"AZURE_SIGNING_PROFILE":      {"ready", "windows"},
		"MACOS_CERTIFICATE":          {"ready", "mac"},
		"MACOS_CERTIFICATE_PASSWORD": {"ready", "mac"},
		"NOTARY_APPLE_ID":            {"ready", "mac"},
		"NOTARY_PASSWORD":            {"ready", "mac"},
		"NOTARY_TEAM_ID":             {"ready", "mac"},
	}
	named := regexp.MustCompile(`secrets\.([A-Za-z_]+)`)
	seen := map[string]bool{}
	for job, lines := range jobs {
		for _, secret := range named.FindAllStringSubmatch(lines, -1) {
			seen[secret[1]] = true
			if !slices.Contains(theirs[secret[1]], job) {
				t.Errorf("the job %q names the secret %s, which is not its own", job, secret[1])
			}
		}
		// Every secret at once, by one word, is handed to no job.
		if strings.Contains(lines, "toJSON(secrets)") || strings.Contains(lines, "secrets: inherit") {
			t.Errorf("the job %q is handed every secret", job)
		}
		// What signs is in the environment: only a job that signs, and the
		// one that says what is there, is of it.
		of := strings.Contains(lines, "\n    environment: release\n")
		if want := slices.Contains([]string{"ready", "windows", "mac", "sign"}, job); of != want {
			t.Errorf("the job %q is of the environment: %v, want %v", job, of, want)
		}
		// Only the draft writes to the repository.
		if writes := strings.Contains(lines, "contents: write"); writes != (job == "draft") {
			t.Errorf("the job %q writes to the repository: %v", job, writes)
		}
	}
	for secret := range theirs {
		if !seen[secret] {
			t.Errorf("no job names the secret %s: the names table says the environment has it", secret)
		}
	}
	// The key signs in one step, and is said to be there by an expression
	// that is true or false: nowhere else is it anything's value.
	if handed := strings.Count(jobs["sign"], "secrets.RELEASE_KEY"); handed != 1 {
		t.Errorf("the job that signs names the key %d times", handed)
	}
	if !strings.Contains(jobs["ready"], "KEY: ${{ secrets.RELEASE_KEY != '' }}") {
		t.Error("the job that says what is there is handed the key itself")
	}
}

func TestTheReleasesRunIsStartedByAReleasesTagOrByHand(t *testing.T) {
	whole, jobs := jobsOf(t)
	before, _, _ := strings.Cut(whole, "\npermissions:\n")
	_, on, found := strings.Cut(before, "\non:\n")
	if !found {
		t.Fatal("the workflow says nothing of what starts it")
	}
	want := `  push:
    tags:
      - "v[0-9]+.[0-9]+.[0-9]+"
      - "v[0-9]+.[0-9]+.[0-9]+-beta.[0-9]+"
  workflow_dispatch:
    inputs:
      version:
`
	if !strings.HasPrefix(on, want) || strings.Contains(on, "branches") || strings.Contains(on, "pull_request") || strings.Contains(on, "schedule") {
		t.Errorf("the workflow is started by more than a release's tag and a hand:\n%s", on)
	}
	if !strings.Contains(whole, "\npermissions:\n  contents: read\n") {
		t.Error("a job of the workflow may write to the repository unless it says so")
	}
	// Every step of somebody else's is the one commit that was read.
	pinned := regexp.MustCompile(`^[^@]+@[0-9a-f]{40} # v[0-9.]+$`)
	for _, uses := range regexp.MustCompile(`(?m)^\s+uses: (.+)$`).FindAllStringSubmatch(whole, -1) {
		if !pinned.MatchString(uses[1]) {
			t.Errorf("a step is somebody's by a name that can move: %s", uses[1])
		}
	}
	// From a tag only, a draft; and a release that would lack a signature is
	// not begun.
	if !strings.HasPrefix(jobs["draft"], "    if: github.event_name == 'push'\n") {
		t.Error("a run by hand makes a draft release")
	}
	for _, line := range []string{
		`[ -n "$missing" ] || exit 0`,
		`if [ "$EVENT" = push ]; then
            echo "::error::A release is not begun without every signature. Not in the environment:$missing"
            exit 1
          fi`,
	} {
		if !strings.Contains(jobs["ready"], line) {
			t.Errorf("a release is begun with a signature missing: the job that says what is there no longer has\n%s", line)
		}
	}
	for job, lines := range jobs {
		if job != "ready" && !strings.Contains(lines, "ready") {
			t.Errorf("the job %q does not wait for the one that holds the version and the signatures", job)
		}
	}
}

// A run by hand signs its list for a use of its own: the key is tried, and
// what it wrote is a release's list to no server, which takes the release's
// namespace alone (internal/signed, held by its own tests).
func TestADryRunsListIsSignedForNoRelease(t *testing.T) {
	_, jobs := jobsOf(t)
	if !strings.Contains(jobs["ready"], `if [ "$EVENT" = push ]; then version=${TAG#v}; use=; else version=$TYPED; use=dry-run; fi`) {
		t.Error("a run by hand is not said to be a dry run where the version is read")
	}
	if !strings.Contains(jobs["sign"], `tools/release.sh sign "$list" "$RUNNER_TEMP/key" $USE`) || !strings.Contains(jobs["sign"], "USE: ${{ needs.ready.outputs.use }}") {
		t.Error("the list is not signed for the use the run is of")
	}
	if !strings.Contains(jobs["sign"], `tools/release.sh held "$list" "$list.sig" $USE`) {
		t.Error("the signature is not held, once made, to the keys the server is built with")
	}
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "tools", "release.sh"))
	if err != nil {
		t.Fatal(err)
	}
	script := string(text)
	for _, line := range []string{
		"\nrehearsal=ecran-dry-run\n",
		`    '') echo "$namespace" ;;` + "\n" + `    dry-run) echo "$rehearsal" ;;`,
		`ssh-keygen -Y sign -f "$2" -n "$use" "$1"`,
		`ssh-keygen -Y verify -f "$keys" -I "$signer" -n "$use" -s "$2" < "$1"`,
	} {
		if !strings.Contains(script, line) {
			t.Errorf("the release's script no longer says: %s", line)
		}
	}
	if domain.ReleaseNamespace == "ecran-dry-run" {
		t.Error("a dry run's signature is a release's")
	}
}
