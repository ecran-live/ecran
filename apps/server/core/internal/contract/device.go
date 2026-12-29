package contract

import "time"

// Device is what the server says to a device that asks who it is to it.
type Device struct {
	// Name is the name the device gave when it was paired.
	Name string `json:"name"`
	// Platform is the word it gave for what it runs.
	Platform string `json:"platform,omitzero"`
	// Since is when it was paired.
	Since time.Time `json:"since"`
	// Guest says that the device is a guest's: the server's owner let
	// somebody in, and this is a device of theirs. Not said of a device of
	// the home's own.
	Guest bool `json:"guest,omitzero"`
}
