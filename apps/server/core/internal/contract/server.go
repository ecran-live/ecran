package contract

// Server is the answer to "what is this, and what does it speak": the one
// question anybody may ask.
type Server struct {
	// Product is always "ecran".
	Product string `json:"product"`
	// Contract lists the versions of the contract the server speaks.
	Contract []string `json:"contract"`
}
