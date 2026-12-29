package contract

// PairingAsk is what a device without a credential sends to be paired: the
// session it made, and its message of the proof.
type PairingAsk struct {
	// Session is the session's id: 16 random bytes of the device's making.
	Session Bytes `json:"session"`
	// Message is the device's message, made from the code it shows.
	Message Bytes `json:"message"`
}

// PairingAnswer is what the server says to a device that asks.
type PairingAnswer struct {
	// State is "waiting" while no code the owner typed answers this
	// device, and "answered" once one does.
	State string `json:"state"`
	// Message is the server's message of the proof, when answered.
	Message Bytes `json:"message,omitzero"`
	// Proof shows that the server holds the code, when answered.
	Proof Bytes `json:"proof,omitzero"`
}

// The states of a pairing's answer.
const (
	Waiting  = "waiting"
	Answered = "answered"
)

// PairingProof is what a device sends once the server's proof was the right
// one: its own proof, and what it says of itself, sealed.
type PairingProof struct {
	// Session is the session of the PairingAsk.
	Session Bytes `json:"session"`
	// Proof shows that the device holds the code.
	Proof Bytes `json:"proof"`
	// Sealed is an Introduction, sealed in the session.
	Sealed Bytes `json:"sealed"`
}

// PairingDone is the server's last word of a pairing.
type PairingDone struct {
	// Sealed is a Handover, sealed in the session.
	Sealed Bytes `json:"sealed"`
}

// Introduction is what a device says of itself, inside the session.
type Introduction struct {
	// Name is what the owner will know the device by.
	Name string `json:"name"`
	// Platform is the word for what the device runs.
	Platform string `json:"platform,omitzero"`
}

// Handover is what the server hands a device it paired, inside the session.
type Handover struct {
	Server HandoverServer `json:"server"`
	// Credential is what the device sends with every request from now on.
	Credential string `json:"credential"`
}

// HandoverServer is the server as the device is to know it.
type HandoverServer struct {
	// Key is the server's public key, as a certificate carries one.
	Key Bytes `json:"key"`
}
