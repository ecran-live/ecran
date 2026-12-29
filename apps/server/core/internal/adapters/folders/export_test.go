package folders

// Within is the folders' reader within other bounds, for a test to reach
// them without making millions of files.
func Within(files, entries, depth int) Folders {
	return Folders{files: files, entries: entries, depth: depth}
}

// PlacesWithin lists folders within other bounds.
func PlacesWithin(home string, listed, entries int) Places {
	return Places{home: home, listed: listed, entries: entries}
}
