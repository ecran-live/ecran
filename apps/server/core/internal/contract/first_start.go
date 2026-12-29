package contract

// FirstStart is what a server says of its first start to an app on its
// home's network: no more than its own page says there to a browser.
type FirstStart struct {
	// State is "open" while the server has no owner and its word is taken,
	// "closed" while it has none and takes no word until it is started
	// again, and "owned" once it has its owner.
	State string `json:"state"`
}

// The states of a first start.
const (
	FirstStartOpen   = "open"
	FirstStartClosed = "closed"
	FirstStartOwned  = "owned"
)
