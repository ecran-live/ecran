package piece

import "os"

// Written is what the server wrote since it was last started, kept in a file
// for its owner to read: the app has no window for it. A first start's word
// is not in it (Line.Written never holds one), and it does not grow without
// end.
type Written struct {
	path     string
	file     *os.File
	kept     int
	saidFull bool
}

const (
	// WrittenMost is how many bytes of a start the file holds at the most.
	WrittenMost = 1 << 20
	writtenFull = "(the server wrote more than is kept here)\n"
)

// NewWritten keeps the lines in the file named.
func NewWritten(path string) *Written {
	return &Written{path: path}
}

// Begin begins the file anew, for its owner alone.
func (w *Written) Begin() {
	if w.file != nil {
		w.file.Close()
	}
	w.kept, w.saidFull = 0, false
	w.file, _ = os.OpenFile(w.path, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o600)
}

// Keep keeps a line of the server's: what of it may be kept.
func (w *Written) Keep(line Line) {
	w.KeepText(line.Written)
}

// KeepText keeps a line of the app's own, among the server's.
func (w *Written) KeepText(text string) {
	if w.file == nil {
		return
	}
	bytes := []byte(text + "\n")
	if w.kept+len(bytes) > WrittenMost {
		if !w.saidFull {
			w.saidFull = true
			w.file.WriteString(writtenFull)
		}
		return
	}
	w.kept += len(bytes)
	w.file.Write(bytes)
}

// Close lets the file go.
func (w *Written) Close() {
	if w.file != nil {
		w.file.Close()
		w.file = nil
	}
}
