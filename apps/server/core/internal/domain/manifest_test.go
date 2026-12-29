package domain_test

import (
	"errors"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

const (
	opens  = "// ==ecran-plugin=="
	closes = "// ==/ecran-plugin=="
	code   = "export async function rows() { return { rows: [] } }\n"
)

func TestAHeadIsReadAsItIsWritten(t *testing.T) {
	for what, c := range map[string]struct{ file, text string }{
		"a head and the code":            {opens + "\n// {\n//   \"name\": \"winners\"\n// }\n" + closes + "\n" + code, "{\n  \"name\": \"winners\"\n}\n"},
		"lines that end as a form's do":  {opens + "\r\n// {}\r\n" + closes + "\r\n" + code, "{}\n"},
		"no space after the two strokes": {opens + "\n//{}\n" + closes + "\n" + code, "{}\n"},
		"one space taken, the rest kept": {opens + "\n//    {}\n" + closes + "\n", "   {}\n"},
		"a line of the two strokes":      {opens + "\n//\n// {}\n//\n" + closes + "\n", "\n{}\n\n"},
		"nothing between the two lines":  {opens + "\n" + closes + "\n" + code, ""},
		"a head and nothing after it":    {opens + "\n// {}\n" + closes, "{}\n"},
		"strokes inside a text":          {opens + "\n// {\"version\": \"a // b */ c\"}\n" + closes + "\n", "{\"version\": \"a // b */ c\"}\n"},
		"the most a head may be":         {opens + "\n// " + strings.Repeat("a", domain.ManifestMost-len(opens)-len(closes)-6) + "\n" + closes + "\n" + code, strings.Repeat("a", domain.ManifestMost-len(opens)-len(closes)-6) + "\n"},
		"the lines' words later, inside": {opens + "\n// {}\n" + closes + "\nconst a = \"" + opens + "\"; // " + closes + "\n", "{}\n"},
	} {
		if text, err := domain.ManifestText(c.file); err != nil || text != c.text {
			t.Errorf("%s: read as %q, %v, and should be %q", what, text, err, c.text)
		}
	}
	for what, c := range map[string]struct {
		file string
		want error
	}{
		"nothing at all":                       {"", domain.ErrNoManifest},
		"the code alone":                       {code, domain.ErrNoManifest},
		"an empty line before the head":        {"\n" + opens + "\n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a space before the head":              {" " + opens + "\n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a comment before the head":            {"// a file plugin\n" + opens + "\n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a mark of a byte order before it":     {"\ufeff" + opens + "\n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a line for a shell before it":         {"#!/usr/bin/env node\n" + opens + "\n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a first line with a space after it":   {opens + " \n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a first line in capitals":             {"// ==Ecran-Plugin==\n// {}\n" + closes + "\n", domain.ErrNoManifest},
		"a userscript's first line":            {"// ==UserScript==\n// @name winners\n// ==/UserScript==\n", domain.ErrNoManifest},
		"the head in a comment of many lines":  {"/* ==ecran-plugin==\n{}\n==/ecran-plugin== */\n", domain.ErrNoManifest},
		"a first line and nothing":             {opens, domain.ErrManifestOpen},
		"a first line and its end of line":     {opens + "\n", domain.ErrManifestOpen},
		"no last line":                         {opens + "\n// {}\n", domain.ErrManifestOpen},
		"no last line, and no end of a line":   {opens + "\n// {}", domain.ErrManifestOpen},
		"a last line with a space after it":    {opens + "\n// {}\n" + closes + " \n// more\n", domain.ErrManifestOpen},
		"a head one byte longer than the most": {opens + "\n// " + strings.Repeat("a", domain.ManifestMost-len(opens)-len(closes)-5) + "\n" + closes + "\n" + code, domain.ErrManifestOpen},
		"a last line that the most cuts":       {opens + "\n// " + strings.Repeat("a", domain.ManifestMost-len(opens)-len(closes)-6) + "\n" + closes + "x\n" + code, domain.ErrManifestOpen},
		"a head without end":                   {opens + "\n" + strings.Repeat("// a\n", domain.ManifestMost) + closes + "\n", domain.ErrManifestOpen},
		"code before the last line":            {opens + "\n// {}\n" + code + closes + "\n", domain.ErrManifestLine},
		"an empty line in the head":            {opens + "\n// {\n\n// }\n" + closes + "\n", domain.ErrManifestLine},
		"a line with one stroke":               {opens + "\n/ {}\n" + closes + "\n", domain.ErrManifestLine},
		"a line that begins with a space":      {opens + "\n // {}\n" + closes + "\n", domain.ErrManifestLine},
		"a comment of many lines in the head":  {opens + "\n/* {} */\n" + closes + "\n", domain.ErrManifestLine},
		// What ends a comment for the interpreter and no line for a reader,
		// and what changes the direction a line is drawn in.
		"a line separator inside a text":         {opens + "\n// {\"version\": \"a\u2028rows = 1\"}\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a paragraph separator inside a text":    {opens + "\n// {\"version\": \"a\u2029rows = 1\"}\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a carriage return inside a line":        {opens + "\n// {\"version\": \"a\rrows = 1\"}\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a change of direction":                  {opens + "\n// {\"hosts\": [\"\u202egro.elpmaxe.stsil\"]}\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a member's name written with an escape": {opens + "\n// {\"name\": \"winners\", \"version\": \"1\", \"kinds\": [\"rows\"], \"h\\u006fsts\": []}\n" + closes + "\n", domain.ErrManifestEscapes},
		"a host written with an escape":          {opens + "\n// {\"name\": \"winners\", \"version\": \"1\", \"kinds\": [\"rows\"], \"hosts\": [\"lists\\u002eexample.org\"]}\n" + closes + "\n", domain.ErrManifestEscapes},
		"a letter from elsewhere":                {opens + "\n// {\"hosts\": [\"lists.ex\u0430mple.org\"]}\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a tab":                                  {opens + "\n//\t{}\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a zero":                                 {opens + "\n// {}\x00\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a byte that is no character":            {opens + "\n// {}\xff\n" + closes + "\n", domain.ErrManifestNotPlain},
		"a space of no width":                    {opens + "\n// {}\u200b\n" + closes + "\n", domain.ErrManifestNotPlain},
		"the first line again, after the head":   {opens + "\n// {}\n" + closes + "\n" + opens + "\n// {}\n" + closes + "\n", domain.ErrManifestTwice},
		"the last line again, after the head":    {opens + "\n// {}\n" + closes + "\n" + code + closes + "\n", domain.ErrManifestTwice},
		"the first line again, as a form's ends": {opens + "\r\n// {}\r\n" + closes + "\r\n" + code + opens + "\r\n", domain.ErrManifestTwice},
		"the first line again, at the very end":  {opens + "\n// {}\n" + closes + "\n" + code + opens, domain.ErrManifestTwice},
	} {
		if text, err := domain.ManifestText(c.file); !errors.Is(err, c.want) || text != "" {
			t.Errorf("%s: read as %q, %v, and should be refused: %v", what, text, err, c.want)
		}
	}
}

func text(of string) *string       { return &of }
func texts(of ...string) *[]string { return &of }

func TestAHeadsMembersAreHeld(t *testing.T) {
	manifest, err := domain.ReadManifest(text("winners"), text("0.3 b"), texts("rows"), texts("lists.example.org", "films.example.com"))
	if err != nil || manifest.Name != "winners" || manifest.Version != "0.3 b" ||
		len(manifest.Kinds) != 1 || manifest.Kinds[0] != domain.KindRows ||
		len(manifest.Hosts) != 2 || manifest.Hosts[0] != "lists.example.org" || manifest.Hosts[1] != "films.example.com" {
		t.Fatalf("a head was read as %+v, %v", manifest, err)
	}
	// A file that fetches nothing says so, with a list of none.
	if manifest, err := domain.ReadManifest(text("winners"), text("1"), texts("rows"), texts()); err != nil || manifest.Hosts == nil || len(manifest.Hosts) != 0 {
		t.Errorf("a head with no hosts was read as %+v, %v", manifest, err)
	}
	four := texts("a.example.org", "b.example.org", "c.example.org", "d.example.org")
	if _, err := domain.ReadManifest(text("winners"), text("1"), texts("rows"), four); err != nil {
		t.Errorf("a head with the most hosts a file may have: %v", err)
	}
	for what, c := range map[string]struct {
		name, version *string
		kinds, hosts  *[]string
		want          error
	}{
		"no name":                       {nil, text("1"), texts("rows"), texts(), domain.ErrManifestMembers},
		"no version":                    {text("winners"), nil, texts("rows"), texts(), domain.ErrManifestMembers},
		"no kinds":                      {text("winners"), text("1"), nil, texts(), domain.ErrManifestMembers},
		"no hosts":                      {text("winners"), text("1"), texts("rows"), nil, domain.ErrManifestMembers},
		"a name in capitals":            {text("Winners"), text("1"), texts("rows"), texts(), domain.ErrNotAPluginName},
		"a name with a space":           {text("prize winners"), text("1"), texts("rows"), texts(), domain.ErrNotAPluginName},
		"a name with a stroke":          {text("winners/new"), text("1"), texts("rows"), texts(), domain.ErrNotAPluginName},
		"an empty name":                 {text(""), text("1"), texts("rows"), texts(), domain.ErrNotAPluginName},
		"the collection's name":         {text(domain.CollectionName), text("1"), texts("rows"), texts(), domain.ErrCollectionsName},
		"an empty version":              {text("winners"), text(""), texts("rows"), texts(), domain.ErrManifestVersion},
		"a version of spaces":           {text("winners"), text("  "), texts("rows"), texts(), domain.ErrManifestVersion},
		"a version with a space after":  {text("winners"), text("1 "), texts("rows"), texts(), domain.ErrManifestVersion},
		"a version of two lines":        {text("winners"), text("1\n2"), texts("rows"), texts(), domain.ErrManifestVersion},
		"a version too long":            {text("winners"), text(strings.Repeat("1", 33)), texts("rows"), texts(), domain.ErrManifestVersion},
		"a version not in ASCII":        {text("winners"), text("\u00e9"), texts("rows"), texts(), domain.ErrManifestVersion},
		"no kind":                       {text("winners"), text("1"), texts(), texts(), domain.ErrManifestKinds},
		"a kind a file does not answer": {text("winners"), text("1"), texts("versions"), texts(), domain.ErrManifestKinds},
		"rows and another":              {text("winners"), text("1"), texts("rows", "versions"), texts(), domain.ErrManifestKinds},
		"rows twice":                    {text("winners"), text("1"), texts("rows", "rows"), texts(), domain.ErrManifestKinds},
		"a kind nobody knows":           {text("winners"), text("1"), texts("related"), texts(), domain.ErrManifestKinds},
		"a fifth host":                  {text("winners"), text("1"), texts("rows"), texts("a.example.org", "b.example.org", "c.example.org", "d.example.org", "e.example.org"), domain.ErrManifestHosts},
		"a host twice":                  {text("winners"), text("1"), texts("rows"), texts("a.example.org", "a.example.org"), domain.ErrManifestHosts},
		"a host in capitals":            {text("winners"), text("1"), texts("rows"), texts("Lists.example.org"), domain.ErrManifestHosts},
		"a host in numbers":             {text("winners"), text("1"), texts("rows"), texts("127.0.0.1"), domain.ErrManifestHosts},
		"a host with its scheme":        {text("winners"), text("1"), texts("rows"), texts("https://lists.example.org"), domain.ErrManifestHosts},
		"a host of this machine":        {text("winners"), text("1"), texts("rows"), texts("localhost"), domain.ErrManifestHosts},
		"hosts that stand for many":     {text("winners"), text("1"), texts("rows"), texts("*.example.org"), domain.ErrManifestHosts},
		"an empty host":                 {text("winners"), text("1"), texts("rows"), texts(""), domain.ErrManifestHosts},
	} {
		if manifest, err := domain.ReadManifest(c.name, c.version, c.kinds, c.hosts); !errors.Is(err, c.want) || manifest.Name != "" {
			t.Errorf("%s: read as %+v, %v, and should be refused: %v", what, manifest, err, c.want)
		}
	}
}
