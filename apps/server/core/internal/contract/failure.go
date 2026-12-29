package contract

// Failure is every answer that is not the one asked for: a word an app can
// tell from the others. New words may come; an app shows one it does not
// know as a failure.
type Failure struct {
	Error FailureWord `json:"error"`
}

// FailureWord carries the word.
type FailureWord struct {
	Word string `json:"word"`
}

// The words the server says so far.
const (
	// NotFound: nothing answers at that path.
	NotFound = "not-found"
	// Refused: the server does not take the request as it came.
	Refused = "refused"
	// NotPaired: the request carries no credential, or one that is no
	// device's of this server: the device is paired again.
	NotPaired = "not-paired"
	// NotEncrypted: a device's question or a play came over plain HTTP. A
	// device speaks to its server encrypted, held to the key it was handed
	// when it was paired.
	NotEncrypted = "not-encrypted"
	// Failed: something inside the server went wrong, and its log says
	// what.
	Failed = "failed"
	// Unavailable: a plugin was asked and none answered, in time or as it
	// should; or the catalogue's source was, and did not. The owner's page
	// and the server's log say which, and why.
	Unavailable = "unavailable"
	// Ended: the version's reference is past its day, or its plugin is no
	// longer on, or the plugin says the version is gone. The device asks
	// what there is to play again.
	Ended = "ended"
	// NotYet: the plugin does not have the version's bytes yet. The device
	// asks again after the seconds the answer names.
	NotYet = "not-yet"
	// Busy: the device, or the guest whose it is, has as many plays flowing
	// as it may, or a guest asked more questions than a guest may. The
	// device asks again after the seconds the answer names.
	Busy = "busy"
	// GuestOver: the device is a guest's whose last day has ended. Its
	// credential is kept: the owner may give the guest another day.
	GuestOver = "guest-over"
	// Taken: another profile of the same home, or of the same guest, has
	// the name. The device asks which profiles there are, and goes on with
	// the one that has it.
	Taken = "taken"
	// Full: the home, or the guest, has as many profiles as one may have.
	Full = "full"
	// NoCatalogue: the server has no catalogue to ask (its owner gave it no
	// key, or the catalogue is switched off), and its own folders hold
	// nothing of what was asked of. An app draws a title by the name and
	// the year it has, without pictures.
	NoCatalogue = "no-catalogue"
)
