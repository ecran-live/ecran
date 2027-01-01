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
		"R2_ACCOUNT_ID":              {"ready", "publish"},
		"R2_ACCESS_KEY_ID":           {"ready", "publish"},
		"R2_SECRET_ACCESS_KEY":       {"ready", "publish"},
	}
	named := regexp.MustCompile(`secrets\.([A-Za-z0-9_]+)`)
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
		// What signs, and what writes the feed, is in the environment: only
		// a job that does either, and the one that says what is there, is
		// of it.
		of := strings.Contains(lines, "\n    environment: release\n")
		if want := slices.Contains([]string{"ready", "windows", "mac", "sign", "publish"}, job); of != want {
			t.Errorf("the job %q is of the environment: %v, want %v", job, of, want)
		}
		// Only the job that publishes writes to the repository, and hands
		// the registry anything.
		for _, may := range []string{"contents: write", "packages: write"} {
			if writes := strings.Contains(lines, may); writes != (job == "publish") {
				t.Errorf("the job %q has %q: %v", job, may, writes)
			}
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
	// A release that would lack a signature, the feed's key or its own
	// words is not begun.
	for _, line := range []string{
		`[ -n "$missing" ] || exit 0`,
		`if [ "$EVENT" = push ]; then
            echo "::error::A release is not begun without all it is made with. Not in the environment:$missing"
            exit 1
          fi`,
		`[ "$FEED" = true ] || missing="$missing the list at the update feed;"`,
		`if [ "$EVENT" = push ]; then
            echo "::error::A release is not begun without its own words: docs/releases/$VERSION.md is not there."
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

// stepsOf is a job's steps, each with its own lines, by its name.
func stepsOf(t *testing.T, job string) (names []string, steps map[string]string) {
	t.Helper()
	steps = map[string]string{}
	parts := strings.Split(job, "\n      - name: ")
	for _, part := range parts[1:] {
		name, lines, _ := strings.Cut(part, "\n")
		name = strings.Trim(name, `"`)
		names = append(names, name)
		steps[name] = lines
	}
	return names, steps
}

// A run by hand makes nothing public: what hands the registry an image, and
// what makes or changes a release's page, is a step of a tag's run alone,
// and a dry run's list is put at the feed where no server asks.
func TestARunByHandMakesNothingPublic(t *testing.T) {
	_, jobs := jobsOf(t)
	names, steps := stepsOf(t, jobs["publish"])
	if len(names) == 0 {
		t.Fatal("the workflow has no job that publishes")
	}
	public := 0
	for _, name := range names {
		lines := steps[name]
		if !strings.Contains(lines, "docker://") && !strings.Contains(lines, "gh release") {
			continue
		}
		public++
		if !strings.HasPrefix(lines, "        if: github.event_name == 'push'\n") {
			t.Errorf("the step %q makes something public in a run by hand", name)
		}
	}
	if public != 3 {
		t.Errorf("%d steps make something public: the image, the page and the registry's names are three", public)
	}
	feed := steps["Put the list at the update feed"]
	for _, line := range []string{
		`if [ -n "$USE" ]; then key=dry-run/$kind.txt; else key=$kind.txt; fi`,
		"USE: ${{ needs.ready.outputs.use }}",
	} {
		if !strings.Contains(feed+jobs["publish"], line) {
			t.Errorf("a dry run's list is put where a server asks: the job no longer has\n%s", line)
		}
	}
	for job, lines := range jobs {
		if job != "publish" && (strings.Contains(lines, "docker://") || strings.Contains(lines, "gh release") || strings.Contains(lines, "put-object")) {
			t.Errorf("the job %q publishes", job)
		}
	}
	// And a dry run's files are put where no server fetches one.
	if !strings.Contains(steps["Put the files a server fetches at the update feed"], `if [ -n "$USE" ]; then under=dry-run/releases/$VERSION; else under=releases/$VERSION; fi`) {
		t.Error("a dry run's files are put where a server fetches a release's")
	}
}

// The files a server fetches are put where a server fetches them, before
// the list that tells a server of them: each once and never over, a file
// that stands there with other bytes failing the run; and each is read back
// as a server fetches it, with nothing followed, and held to its line.
func TestTheFilesAServerFetchesArePutBeforeTheListAndNeverOver(t *testing.T) {
	_, jobs := jobsOf(t)
	_, steps := stepsOf(t, jobs["publish"])
	files := steps["Put the files a server fetches at the update feed"]
	for _, line := range []string{
		`names=$(tools/release.sh fetched "$list")`,
		`key="$under/$name"`,
		`--if-none-match '*' > /dev/null 2> "$RUNNER_TEMP/said"; then`,
		`if ! cmp -s "$RUNNER_TEMP/stands" "$file"; then`,
		`if [ "$(sha256sum < "$file" | cut -d' ' -f1)  $(stat -c %s "$file")" != "$line" ]; then`,
		`"$FEED/$key" || echo 000)`,
		`cmp "$back" "$file"`,
		`-H 'User-Agent: Ecran-server (https://ecran.live)'`,
		`if grep -i -q '^content-encoding:' "$RUNNER_TEMP/head"; then`,
	} {
		if !strings.Contains(files, line) {
			t.Errorf("the step that puts a release's files at the feed no longer has\n%s", line)
		}
	}
	// A release's file is put with the condition that none stands there;
	// the one put without it is a dry run's.
	if strings.Count(files, "put-object") != 2 || strings.Count(files, "--if-none-match '*'") != 1 || strings.Contains(files, "--location") || strings.Contains(files, "curl -L") {
		t.Error("a release's file may be put over one that stands, or is read back through a redirect, which a server does not follow")
	}
	// Where the run puts a file is where a server fetches it.
	version, _ := domain.ReadReleaseVersion("0.1.0-beta.2")
	by, _ := domain.ReadInstalledBy("setup", "windows", "amd64")
	name := by.File(version)
	if at := domain.UpdateFileAddress(version, name); at != "https://"+domain.UpdatesHost+"/releases/0.1.0-beta.2/"+name {
		t.Errorf("a server fetches a file at %s, and the run puts it under releases/<version>/", at)
	}
}

// The order in which a release is made public: its image under its version,
// the page with every file, and only then the list at the feed, so that no
// server is told of a version that cannot be downloaded; the names that move
// last. One run at a time does it, and a list is put only where the script
// lets it, read back as a server asks and held as a server holds it.
func TestTheListIsPutAtTheFeedLastAndNotOverANewerOne(t *testing.T) {
	_, jobs := jobsOf(t)
	names, steps := stepsOf(t, jobs["publish"])
	order := []string{"Hand the image to the registry", "Make the release's page public", "Put the files a server fetches at the update feed", "Put the list at the update feed", "Move the registry's names"}
	at := -1
	for _, name := range order {
		next := slices.Index(names, name)
		if next <= at {
			t.Fatalf("the step %q is not after the one before it: %v", name, names)
		}
		at = next
	}
	if !strings.Contains(jobs["publish"], "\n    concurrency:\n      group: feed\n      cancel-in-progress: false\n") {
		t.Error("two runs may write the feed at once")
	}
	if !strings.Contains(steps["Make the release's page public"], `gh release edit "v$VERSION" --draft=false`) {
		t.Error("the page is not made public before the list is put at the feed")
	}
	feed := steps["Put the list at the update feed"]
	for _, line := range []string{
		`tools/release.sh feed "$list" "$list.sig" > "$new"`,
		`does=$(tools/release.sh over "$stands" "$new")`,
		`if [ "$does" = put ]; then`,
		`cmp "$back" "$new"`,
		`tools/release.sh held "$RUNNER_TEMP/back.txt" "$RUNNER_TEMP/back.sig" $USE`,
		`-H 'User-Agent: Ecran-server (https://ecran.live)'`,
	} {
		if !strings.Contains(feed, line) {
			t.Errorf("the step that writes the feed no longer has\n%s", line)
		}
	}
	if strings.Count(feed, "put-object") != 1 || strings.Contains(feed, "--location") || strings.Contains(feed, "curl -L") {
		t.Error("the feed is written more than once a run, or read back through a redirect, which a server does not follow")
	}
	if domain.UpdatesHost != "updates.ecran.live" || !strings.Contains(jobs["publish"], "FEED: https://"+domain.UpdatesHost+"\n") {
		t.Error("the run reads the feed back at another name than a server asks")
	}
	// The image is handed on with its parts unchanged, and is held to the
	// digest the two files themselves give.
	image := steps["Hand the image to the registry"]
	for _, line := range []string{
		`skopeo copy --all --preserve-digests "oci-archive:$RUNNER_TEMP/image.tar:$VERSION" "docker://$IMAGE:$VERSION"`,
		`if [ "sha256:$said" != "$DIGEST" ]; then`,
	} {
		if !strings.Contains(image, line) {
			t.Errorf("the step that hands the image on no longer has\n%s", line)
		}
	}
}
