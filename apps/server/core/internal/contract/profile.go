package contract

// Profile is somebody who watches, as a device is shown them and as a
// device says them: one of the home's people, or one under the guest whose
// the device is.
type Profile struct {
	// ID is what the profile is known by among those the device is shown.
	// A device made it.
	ID string `json:"id"`
	// Name is what its people call it.
	Name string `json:"name"`
	// Colour is which of an app's colours its picture has, from 0. It is
	// always said: a profile without one is not one.
	Colour *int `json:"colour"`
	// Picture names which of an app's pictures it has; without one, or with
	// one an app does not know, the name's first letter is drawn.
	Picture string `json:"picture,omitzero"`
}

// Profiles are the profiles a device is shown: those of whose it is.
type Profiles struct {
	Profiles []Profile `json:"profiles"`
}
