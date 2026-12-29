//go:build unix

package records

import "os"

// replaceFile puts a new file in an old one's place. On these systems a
// rename inside one folder is atomic.
func replaceFile(from, to string) error {
	return os.Rename(from, to)
}

// syncFolder forces the folder's own entry for the new file to the disk:
// without it the rename can be lost with the power.
func syncFolder(dir string) error {
	folder, err := os.Open(dir)
	if err != nil {
		return err
	}
	defer folder.Close()
	return folder.Sync()
}
